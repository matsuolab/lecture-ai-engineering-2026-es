# lambda/index.py
import json
import os
import boto3
import re  # Importar el módulo de expresiones regulares.
from datetime import datetime, timedelta, timezone
from botocore.config import Config
from botocore.exceptions import ClientError


# Extraer la región del contexto de Lambda.
def extract_region_from_arn(arn):
    # Formato del ARN: arn:aws:lambda:region:account-id:function:function-name
    match = re.search('arn:aws:lambda:([^:]+):', arn)
    if match:
        return match.group(1)
    return "us-east-1"  # Región predeterminada

# Inicializar el cliente global antes de ejecutar el manejador.
bedrock_client = None
bedrock_region = None

# ID del modelo
MODEL_ID = os.environ.get("MODEL_ID", "us.amazon.nova-lite-v1:0")

# ------------------------------------------------------------
# Acceso alternativo al Bedrock compartido
# Temporal para la clase 07. No se usa en el proyecto final.
# El rol compartido se elimina después de la fecha límite de la tarea.
#
# Si Bedrock no está disponible en tu cuenta (verificación pendiente o cuota
# diaria de tokens igual a cero), asume el rol compartido de la cuenta del curso
# e invoca Bedrock allí. Solo están disponibles los modelos Amazon Nova.
# ------------------------------------------------------------
SHARED_BEDROCK_ROLE_ARN = os.environ.get("SHARED_BEDROCK_ROLE_ARN", "")
use_shared_bedrock = False   # Tras el cambio, esta instancia de Lambda sigue usando el acceso compartido.
shared_bedrock_client = None
shared_bedrock_expiration = None


def cannot_use_own_bedrock(error):
    # Comprobar si el error indica que Bedrock no está disponible en la cuenta.
    if not isinstance(error, ClientError):
        return False
    code = error.response.get("Error", {}).get("Code", "")
    message = error.response.get("Error", {}).get("Message", "")
    return ((code == "AccessDeniedException" and "being verified" in message)
            or (code == "ThrottlingException" and "tokens per day" in message))


def get_shared_bedrock_client():
    # Asumir el rol compartido y crear un cliente de Bedrock con sus credenciales temporales.
    # Las credenciales caducan tras una hora. Renuévalas cuando queden menos de cinco minutos.
    global shared_bedrock_client, shared_bedrock_expiration
    now = datetime.now(timezone.utc)
    if shared_bedrock_client is None or shared_bedrock_expiration - now < timedelta(minutes=5):
        sts = boto3.client('sts', region_name=bedrock_region)
        credentials = sts.assume_role(
            RoleArn=SHARED_BEDROCK_ROLE_ARN,
            RoleSessionName="simplechat-shared-bedrock"
        )["Credentials"]
        shared_bedrock_client = boto3.client(
            'bedrock-runtime',
            region_name=bedrock_region,
            aws_access_key_id=credentials["AccessKeyId"],
            aws_secret_access_key=credentials["SecretAccessKey"],
            aws_session_token=credentials["SessionToken"]
        )
        shared_bedrock_expiration = credentials["Expiration"]
    return shared_bedrock_client


def invoke_bedrock(**kwargs):
    # Invocar primero Bedrock en tu cuenta. Usar el acceso compartido solo si no está disponible.
    global use_shared_bedrock
    if not use_shared_bedrock:
        try:
            return bedrock_client.invoke_model(**kwargs)
        except ClientError as error:
            if not SHARED_BEDROCK_ROLE_ARN or not cannot_use_own_bedrock(error):
                raise
            print("This account cannot use Bedrock yet:", error.response["Error"]["Code"])
            print("Switching to the shared Bedrock role (temporary, for lecture 7):", SHARED_BEDROCK_ROLE_ARN)
            use_shared_bedrock = True
    return get_shared_bedrock_client().invoke_model(**kwargs)

# Limitar el tamaño de cada solicitud para controlar el coste de Bedrock.
MAX_MESSAGE_CHARS = 4000     # Caracteres por mensaje
MAX_HISTORY_MESSAGES = 20    # Mensajes del historial que se envían al modelo, descartando primero los más antiguos

# Cabeceras de respuesta HTTP para la interfaz (CORS)
RESPONSE_HEADERS = {
    "Content-Type": "application/json",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token",
    "Access-Control-Allow-Methods": "OPTIONS,POST"
}


# Excepción para solicitudes no válidas (devuelve HTTP 400).
class BadRequest(Exception):
    pass


def make_response(status_code, body):
    return {
        "statusCode": status_code,
        "headers": RESPONSE_HEADERS,
        "body": json.dumps(body)
    }


# Validar el cuerpo de la solicitud y extraer el mensaje y el historial.
def parse_request(event):
    try:
        body = json.loads(event.get('body') or '')
    except json.JSONDecodeError:
        raise BadRequest("request body must be JSON")
    if not isinstance(body, dict):
        raise BadRequest("request body must be a JSON object")

    message = body.get('message')
    if not isinstance(message, str) or not message.strip():
        raise BadRequest("message must be a non-empty string")
    if len(message) > MAX_MESSAGE_CHARS:
        raise BadRequest(f"message must be at most {MAX_MESSAGE_CHARS} characters")

    conversation_history = body.get('conversationHistory', [])
    if not isinstance(conversation_history, list):
        raise BadRequest("conversationHistory must be a list")
    for msg in conversation_history:
        if (not isinstance(msg, dict)
                or msg.get("role") not in ("user", "assistant")
                or not isinstance(msg.get("content"), str)
                or len(msg["content"]) > MAX_MESSAGE_CHARS):
            raise BadRequest("conversationHistory has an invalid message")

    # Conservar solo los últimos MAX_HISTORY_MESSAGES mensajes.
    # La conversación debe empezar con el usuario. Descarta los turnos iniciales del asistente.
    history = conversation_history[-MAX_HISTORY_MESSAGES:]
    while history and history[0]["role"] != "user":
        history = history[1:]

    return message, history


def lambda_handler(event, context):
    try:
        # Obtener la región del contexto e inicializar el cliente.
        global bedrock_client, bedrock_region
        if bedrock_client is None:
            bedrock_region = extract_region_from_arn(context.invoked_function_arn)
            # Reintentar como máximo una vez para no retrasar el cambio a la cuenta compartida.
            bedrock_client = boto3.client('bedrock-runtime', region_name=bedrock_region,
                                          config=Config(retries={"mode": "standard", "max_attempts": 2}))
            print(f"Initialized Bedrock client in region: {bedrock_region}")

        # El evento puede contener tokens en Authorization y direcciones de correo,
        # así que no registres el evento sin filtrar.

        # Analizar el cuerpo de la solicitud.
        message, conversation_history = parse_request(event)

        print("Processing message:", message)
        print("Using model:", MODEL_ID)

        # Usar el historial de la conversación.
        messages = conversation_history.copy()

        # Añadir el mensaje del usuario.
        messages.append({
            "role": "user",
            "content": message
        })

        # Construir el cuerpo de la solicitud para Nova Lite.
        # Incluir el historial de la conversación.
        bedrock_messages = []
        for msg in messages:
            if msg["role"] == "user":
                bedrock_messages.append({
                    "role": "user",
                    "content": [{"text": msg["content"]}]
                })
            elif msg["role"] == "assistant":
                bedrock_messages.append({
                    "role": "assistant",
                    "content": [{"text": msg["content"]}]
                })

        # Cuerpo de la solicitud para invoke_model
        request_payload = {
            "messages": bedrock_messages,
            "inferenceConfig": {
                "maxTokens": 512,
                "stopSequences": [],
                "temperature": 0.7,
                "topP": 0.9
            }
        }

        # Usar ensure_ascii=False para mantener legible el texto Unicode sin secuencias de escape.
        print("Calling Bedrock invoke_model API with payload:", json.dumps(request_payload, ensure_ascii=False))

        # Llamar a invoke_model con Bedrock compartido si no está disponible en la cuenta.
        response = invoke_bedrock(
            modelId=MODEL_ID,
            body=json.dumps(request_payload),
            contentType="application/json"
        )

        # Analizar la respuesta.
        response_body = json.loads(response['body'].read())
        print("Bedrock response:", json.dumps(response_body, default=str, ensure_ascii=False))

        # Validar la respuesta.
        if not response_body.get('output') or not response_body['output'].get('message') or not response_body['output']['message'].get('content'):
            raise Exception("No response content from the model")

        # Obtener la respuesta del asistente.
        assistant_response = response_body['output']['message']['content'][0]['text']

        # Añadir la respuesta del asistente al historial.
        messages.append({
            "role": "assistant",
            "content": assistant_response
        })

        # Devolver una respuesta correcta.
        return make_response(200, {
            "success": True,
            "response": assistant_response,
            "conversationHistory": messages
        })

    except BadRequest as error:
        print("Bad request:", str(error))
        return make_response(400, {
            "success": False,
            "error": str(error)
        })

    except Exception as error:
        # Dejar los detalles de diagnóstico, incluidos los ARN de roles, solo en los registros.
        print("Error:", str(error))
        return make_response(500, {
            "success": False,
            "error": "Internal server error"
        })
