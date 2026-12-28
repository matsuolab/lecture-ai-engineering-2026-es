# Clase 07 — Práctica y tarea de despliegue de un chat en AWS

## Objetivos

Despliega una aplicación de chat de Amazon Bedrock en la cuenta AWS que te asignó el curso. Con Terraform, revisa la cuenta, los recursos y los permisos antes de aplicar un plan. Comprueba el acceso, las respuestas y los registros, calcula el coste mensual aproximado y practica un cambio, un redespliegue y la limpieza.

Trabaja en GitHub Codespaces desde tu fork. Accede con `aws sso login`. La práctica usa Bedrock. En Avanzado 1 puedes reutilizar la clave de Gemini de la clase 01.

## Aplicación y archivos

[simplechat](../../simplechat/) requiere autenticación. Consulta el [diagrama](../../simplechat/architecture.png) y el [README](../../simplechat/README.md).

| Función | Servicio | Definición |
|---|---|---|
| Distribución web | CloudFront | `frontend_hosting.tf` |
| Archivos web | S3 | `frontend_hosting.tf`, `frontend_upload.tf` |
| Inicio de sesión | Cognito | `cognito.tf` |
| Entrada de la API | API Gateway | `api_gateway.tf` |
| Procesamiento | Lambda (Python) | `lambda.tf`, `simplechat/lambda/index.py` |
| Respuestas | Bedrock (Amazon Nova Lite) | `lambda.tf` define modelo y permisos |
| Registros | CloudWatch Logs | `lambda.tf` |

Los archivos Terraform están en [simplechat/terraform](../../simplechat/terraform/). En la práctica solo editas `terraform.tfvars`, a partir de [terraform.tfvars.example](../../simplechat/terraform/terraform.tfvars.example). En STEP 2 ejecutas el [script de estado](../../simplechat/scripts/setup-state-bucket.sh) y compilas el [frontend React](../../simplechat/frontend/) con Vite. En la limpieza usas el [script de eliminación](../../simplechat/scripts/delete-state-bucket.sh).

## Coste y limpieza

Los recursos de AWS siguen generando costes aunque detengas o borres Codespaces. Entrega la práctica y la tarea y haz la [limpieza](#cleanup) al terminar. Si continúas después del plazo, indica cuándo limpiarás en `answer.md` y actualízalo después. El estado en S3 permite [retomar desde otro Codespace](#new-codespace).

## Práctica (30 minutos)

Desde la preparación hasta STEP 6 se tarda unos 26 minutos. Puedes prepararte antes de clase.

### Preparación — Crea lec07 y reconstruye el entorno (5 min)

1. En tu fork, elige **Sync fork → Update branch** si hay una actualización.
2. En la terminal:

```bash
git switch main
git pull --no-rebase
git switch -c lec07
```

3. Ejecuta **Codespaces: Rebuild Container** desde la barra de búsqueda y confirma **Rebuild**. Tarda unos minutos y conserva los archivos.
4. Al volver a conectarte, comprueba la rama y las versiones:

```bash
git branch --show-current
terraform version
aws --version
node --version
```

Si ya existe la rama o aún estás en `main`, usa `git switch lec07`. Si falta Terraform, reconstruye o crea otro Codespace. Guarda en un commit los cambios de la rama anterior antes de cambiar. Si el pull produce conflictos, usa `git merge --abort` y sigue el procedimiento siguiente.

#### Si tienes trabajo anterior sin terminar

Parte de la etiqueta `lec07-start` de este repositorio y reconstruye el contenedor según el punto 3. Usa también este método ante conflictos en Sync fork y conserva tus commits evitando **Discard commits**. `-f` actualiza tu copia local de la etiqueta.

```bash
git fetch -f https://github.com/matsuolab/lecture-ai-engineering-2026-es.git tag lec07-start
git switch -c lec07 lec07-start
```

### STEP 1 — Accede a AWS y verifica la cuenta (3 min)

La primera vez configura el perfil mediante un código de dispositivo:

```bash
aws configure sso --use-device-code
```

| Pregunta | Valor |
|---|---|
| SSO session name | `aie-sso` |
| SSO start URL | `https://d-9567b5c296.awsapps.com/start` |
| SSO region | `ap-northeast-1` |
| SSO registration scopes | Pulsa Enter para `sso:account:access` |
| URL y código del dispositivo | Autoriza el inicio de sesión en el navegador para continuar. |
| Default client Region | `us-east-1` |
| CLI default output format | `json` |
| Profile name | `lecture-practical-ai-engineering` |

Abre la URL que muestra la CLI (`https://d-9567b5c296.awsapps.com/start/#/device`) en el navegador, introduce el código de tu terminal y autoriza el inicio de sesión para continuar con la configuración. La CLI selecciona automáticamente la cuenta y el rol `Student`. El acceso SSO está en Tokio y la aplicación se despliega en Virginia del Norte. En sesiones posteriores o si caduca tu sesión, ejecuta el siguiente comando.

```bash
aws sso login --use-device-code --profile lecture-practical-ai-engineering
```

En cada terminal nueva, selecciona y verifica el perfil:

```bash
export AWS_PROFILE=lecture-practical-ai-engineering
aws sts get-caller-identity
```

Comprueba tu identificador en `Account` y el prefijo `AWSReservedSSO_Student_` en `Arn`. El ARN contiene tu correo. Omite esos datos de la entrega y del chat. Prueba Bedrock:

```bash
aws bedrock-runtime converse \
  --model-id us.amazon.nova-lite-v1:0 \
  --messages '[{"role":"user","content":[{"text":"Hello"}]}]' \
  --query 'output.message.content[0].text' --output text
```

Una línea de respuesta indica que funciona. Si aparece `AccessDeniedException` (cuenta en verificación) o `ThrottlingException` (límite diario), continúa con STEP 2. Consulta [Bedrock compartido](#shared-bedrock).

### STEP 2 — Prepara el estado y compila la interfaz (3 min)

Desde la raíz, ejecuta el script. Confirma la misma cuenta que en STEP 1 y revisa el `terraform/backend.hcl` generado.

```bash
./simplechat/scripts/setup-state-bucket.sh
```

```bash
cd simplechat/frontend
npm ci
npm run build
cd ../terraform
```

El bucket `simplechat-tfstate-<cuenta>-<región>` bloquea el acceso público y usa versionado y cifrado. Si ya existe, se reutiliza. El estado persiste al borrar el Codespace y permite gestionar y eliminar los recursos. Git ignora `backend.hcl`, que contiene el ID de cuenta. Los archivos compilados están en `simplechat/frontend/build/`.

### STEP 3 — Revisa el plan (3 min)

En `simplechat/terraform`, copia la configuración de ejemplo:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Quita el comentario de `allowed_account_ids` y escribe tu cuenta para bloquear otras cuentas. Sustituye `you@example.com` en `allowed_emails` por tu dirección. Solo las direcciones registradas pueden iniciar sesión. No se permite registrarse desde la interfaz.

```hcl
allowed_account_ids = ["123456789012"]
allowed_emails      = ["your-name@example.ac.jp"]
```

Inicializa el backend S3 y descarga el proveedor fijado en `.terraform.lock.hcl`. Si el formato es correcto, `fmt -check` no muestra nada. Valida y guarda el plan.

```bash
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out=day7.tfplan
```

Para un correo espera `Plan: 36 to add, 0 to change, 0 to destroy.`; cada correo adicional suma un recurso. Localiza CloudFront, el grupo y el usuario de Cognito y la función Lambda. Comprueba `bedrock:InvokeModel`, `bedrock:InvokeModelWithResponseStream` y `sts:AssumeRole` para el [rol compartido](#shared-bedrock) en `aws_iam_role_policy.chat_lambda_bedrock`. Detente si hay eliminaciones, reemplazos, permisos amplios o una cuenta inesperados.

5. Muestra el plan guardado con los ID y los correos ocultos:

```bash
terraform show -no-color day7.tfplan | sed -E 's/[0-9]{12}/<ACCOUNT_ID>/g; s/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+/<EMAIL>/g'
```

Usa este comando para censurar los IDs y correos cada vez que copies un fragmento, incluso para la tarea. Revísalo antes de pegarlo. Para la práctica copia solo desde `# aws_lambda_function.chat will be created` hasta la llave de cierre. Inspecciona nombre, runtime, `MODEL_ID`, `SHARED_BEDROCK_ROLE_ARN` y tiempo límite.

### STEP 4 — Aplica el plan y obtén la URL (5 min)

```bash
terraform apply day7.tfplan
terraform output
```

Con un usuario espera `Apply complete! Resources: 36 added, 0 changed, 0 destroyed.`. CloudFront tarda unos 3–5 minutos. Cognito envía correos de invitación. Registra la última línea y `cloudfront_distribution_id`. Usa `cloudfront_url` en tu navegador y mantenla fuera de la entrega.

```text
api_gateway_url = "https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com/prod/"
aws_account_id = "123456789012"
aws_region = "us-east-1"
chat_api_endpoint = "https://xxxxxxxxxx.execute-api.us-east-1.amazonaws.com/prod/chat"
chat_lambda_function_name = "simplechat-chat"
cloudfront_distribution_id = "EXXXXXXXXXXXXX"
cloudfront_url = "https://dxxxxxxxxxxxxx.cloudfront.net"
model_id = "us.amazon.nova-lite-v1:0"
user_pool_client_id = "xxxxxxxxxxxxxxxxxxxxxxxxxx"
user_pool_id = "us-east-1_xxxxxxxxx"
website_bucket_name = "simplechat-web-xxxxxxxxxxxxxxxxxxxxxxxxxx"
```

El archivo de plan asegura que solo se apliquen los cambios revisados. Si el estado cambió, Terraform muestra `Saved plan is stale`.

### STEP 5 — Comprueba acceso, respuesta y registros (5 min)

1. Abre `cloudfront_url`. Busca el correo **simplechat: temporary password**.
2. En **Email** y **Password** introduce tu correo y contraseña temporal, pulsa **Sign in** y confirma una nueva contraseña de al menos ocho caracteres con mayúsculas, minúsculas y dígitos.
3. Envía una pregunta corta y verifica la respuesta.
4. Desde la terminal prueba la API sin iniciar sesión. Debe devolver 401 desde el autorizador Cognito en API Gateway. Esta petición no llega a Lambda.

```bash
curl -i -X POST "$(terraform output -raw chat_api_endpoint)" \
  -H 'Content-Type: application/json' \
  -d '{"message":"hello","conversationHistory":[]}'
```

Consulta los registros de la pregunta autenticada:

```bash
aws logs tail "/aws/lambda/$(terraform output -raw chat_lambda_function_name)" --since 10m \
  --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT'
```

Pega solo esas líneas en `answer.md`. `Using model:` muestra el modelo, `Bedrock response:` incluye `usage` con tokens de entrada y salida, y `REPORT` muestra tiempo y memoria. Busca el correo en spam si falta. La contraseña temporal caduca a los siete días. Consulta [solución de problemas](#troubleshooting) para reenviarla. La pantalla no ofrece **Create Account**.

### STEP 6 — Registra y entrega (2 min)

Pega los resultados de STEP 3–5 en [answer.md](answer.md). Comprueba con `git status` que solo cambió ese archivo. Git ignora `terraform.tfvars` y `backend.hcl`.

```bash
cd ../..
git status
git add lectures/07/answer.md
git commit -m "Práctica clase 07"
git push -u origin lec07
```

Abre un PR de `lec07` a `main` dentro de tu fork. Si no terminaste, entrega lo hecho y continúa en la misma rama. Conserva los recursos para la [tarea](#homework).

<a id="cleanup"></a>

### Limpieza

Al terminar con AWS, elimina la aplicación y el estado. Para volver a empezar tendrás que ir a STEP 2. Registra el resultado en el apartado de limpieza y haz push. Si pospones la limpieza, anota cuándo la harás, mantén privada la URL y recuerda que siguen los costes.

Comprueba el plan de eliminación antes de confirmar con `yes`. CloudFront puede tardar 3–10 minutos.

```bash
cd simplechat/terraform
terraform plan -destroy
terraform destroy
```

Al ver `Destroy complete!` (36 recursos para un correo en la práctica), borra el bucket de estado. El script pide su nombre exacto y se detiene si aún quedan recursos administrados.

```bash
cd ../..
./simplechat/scripts/delete-state-bucket.sh
```

Verifica en la consola AWS que no quedan tus recursos de S3, CloudFront, Lambda, API Gateway, Cognito ni CloudWatch Logs. Si creaste el secreto de Gemini, elimínalo según el [paso 4](#gemini). Elige **Stop Current Codespace**.

<a id="new-codespace"></a>

### Retomar en un Codespace nuevo

El estado permanece en S3. Configura SSO si aún no lo hiciste y ejecuta desde la raíz:

```bash
aws sso login --use-device-code --profile lecture-practical-ai-engineering
export AWS_PROFILE=lecture-practical-ai-engineering
aws sts get-caller-identity
./simplechat/scripts/setup-state-bucket.sh
cd simplechat/frontend && npm ci && npm run build && cd ../terraform
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend.hcl
terraform plan
```

Vuelve a introducir la cuenta, correos y modelo en `terraform.tfvars`. Ejecuta el plan después. Con los mismos valores debe decir `No changes.`.

<a id="shared-bedrock"></a>

### Bedrock compartido

Es temporal para esta clase. El rol compartido desaparece después de la entrega. Lambda intenta primero tu cuenta; si falla por verificación (`AccessDeniedException`) o cupo diario cero (`ThrottlingException`), asume `shared_bedrock_role_arn`. La instancia activa sigue usando ese rol. Añade `?Switching` al filtro para verlo.

El rol solo admite modelos Amazon Nova, como `us.amazon.nova-lite-v1:0` y `us.amazon.nova-micro-v1:0`. Otros modelos o la retirada del rol pueden dar 500. El cupo es compartido. Si ves 429 en el registro, espera y repite. Los proyectos posteriores requieren tu propia cuenta operativa.

<a id="troubleshooting"></a>

### Solución de problemas

Comparte el error sin IDs, tokens, contraseñas ni correos.

| Síntoma | Qué comprobar |
|---|---|
| Terraform no existe | Reconstruye el contenedor |
| SSO caducó o no hay credenciales | Repite el acceso y exporta `AWS_PROFILE` |
| AWS account ID not allowed | Comprueba la cuenta y `allowed_account_ids` |
| Backend initialization required | Crea `backend.hcl` en STEP 2 y ejecuta init |
| No aparece `frontend/build/index.html` | Compila la interfaz |
| Estado bloqueado | Espera a que termine el otro comando |
| Invitación perdida o caducada | Revisa spam. Para reenviar usa Cognito `admin-create-user` y `--message-action RESEND` tal como indica el README |
| Incorrect username or password | Verifica correo, contraseña y lista de acceso. Ejecuta plan y apply después de ajustarla |
| 500 | Revisa `Error:` de Lambda, el ID del modelo, los permisos y el cupo compartido |
| Eliminación o reemplazo inesperado | Detente antes de apply y revisa `git diff` |

El [README de simplechat](../../simplechat/README.md) explica las pruebas aisladas.

<a id="homework"></a>

## Tarea — Trabaja en orden y entrega lo que completes

Sigue **Básico → Implementación → Avanzado 1 → Avanzado 2**. Documenta y revierte los cambios de Implementación y Avanzado 1 antes de continuar. Avanzado 2 parte de Básico. Haz la [limpieza](#cleanup) al terminar con AWS.

### Básico

Completa STEP 5. Registra hora, modelo, tokens y duración. Explica quién puede ver la interfaz y usar la API, qué requiere acceso y si es posible registrarse. Relaciona la arquitectura con `terraform state list`. Estima la inferencia mensual (p. ej., 100 usuarios × 10 preguntas × 20 días = 20 000). Usa `usage` y [los precios del modelo](https://aws.amazon.com/bedrock/pricing/): preguntas × (tokens de entrada × precio de entrada + tokens de salida × precio de salida). El historial aumenta la entrada. Añade ejecución, almacenamiento y tráfico, antes de descuentos de la capa gratuita.

### Implementación

Cambia una cosa y compara la misma pregunta. Cambiar `model_id` a Nova Micro actualiza `MODEL_ID`; cambiar `maxTokens` o `temperature` en `index.py` modifica `source_code_hash`; compilar nuevo texto genera nuevos archivos con hash y elimina los anteriores. Detente si se reemplaza el bucket o la distribución. Para otro modelo revisa permisos, formato y precio.

```bash
cd simplechat/terraform
terraform plan -out=day7.tfplan
terraform apply day7.tfplan
```

Registra razón, plan censurado, resultados y reversión. Revisa `git diff` y restaura archivos rastreados. Restaura manualmente `terraform.tfvars`. Repite plan y apply antes de continuar.

### Avanzado 1 — Cambia el proveedor del LLM

Edita `invoke_bedrock(...)` en `simplechat/lambda/index.py`. Prueba primero una solicitud mínima y luego redespliega. Puedes usar Gemini (clave `GEMINI_API_KEY`), otra API u Ollama con acceso autenticado (por ejemplo, ngrok). Comprueba autenticación, límites, precio, capacidad y parada. Diagnostica 404/HTTPS, 401/403, 400/422, formato de respuesta, 429 y tiempos (Lambda 30 s, API Gateway 29 s).

<a id="gemini"></a>

#### Conectar Gemini

1. Envía una solicitud de prueba:

```bash
curl -s "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent" \
  -H "x-goog-api-key: $GEMINI_API_KEY" \
  -H "Content-Type: application/json" \
  -d '{"contents":[{"role":"user","parts":[{"text":"Resume la historia de Momotaro en tres líneas."}]}]}'
```

Lee `candidates[0].content.parts[0].text` y `usageMetadata`.
2. Cambia `invoke_model` e IAM por `generateContent` y `x-goog-api-key`. Convierte `messages` a `contents`, `content` a `parts` y `assistant` a `model` solo para Gemini. Conserva `conversationHistory`. Usa `generationConfig/maxOutputTokens` y mapea texto y tokens. Puedes usar `urllib.request`; incluye las bibliotecas externas en el paquete Lambda. Usa `model_id = "gemini-3.5-flash-lite"` para `MODEL_ID`.
3. Guarda la clave fuera de Terraform. Las variables y `aws_secretsmanager_secret_version` dejarían su valor en el estado, incluso con `sensitive = true`.

```bash
aws secretsmanager create-secret --name simplechat/gemini-api-key --secret-string "$GEMINI_API_KEY"
```

En `lambda.tf` lee solo los metadatos con `data "aws_secretsmanager_secret"`. Autoriza `secretsmanager:GetSecretValue` solo para ese secreto y pasa su ARN en el entorno. Lee `get_secret_value(SecretId=...)["SecretString"]` con boto3 y conserva el valor en memoria. Comprueba IAM, código y entorno en el plan. Puedes retirar permisos de Bedrock que ya no uses.

4. Elimina el secreto después de la [limpieza](#cleanup). Terraform no lo gestiona y cuesta unos 0,40 USD al mes.

```bash
aws secretsmanager delete-secret --secret-id simplechat/gemini-api-key --force-delete-without-recovery
```

Evita claves en código o Git. Otros usuarios consumen tu cuota. Gemini puede usar solicitudes de la capa gratuita para mejorar sus servicios; evita datos personales o confidenciales. Registra fallos como 429 y los motivos de la solución.

<a id="restore-bedrock"></a>

#### Restaura Bedrock antes de Avanzado 2

Revisa el diff y restaura `simplechat/lambda/index.py`, `simplechat/terraform/lambda.tf` y cualquier otro cambio. Usa `git restore --source=<commit> <archivo>` si ya lo guardaste en un commit. Vuelve a `model_id = "us.amazon.nova-lite-v1:0"` a mano. Revisa la retirada del permiso de Secrets Manager y el cambio de Lambda. Si el permiso era un recurso separado se eliminará. Aplica y comprueba la respuesta y `Using model:`. Documenta el resultado y borra el secreto en la limpieza.

<a id="blue-green"></a>

### Avanzado 2 — Blue/Green y reversión

La versión inmutable Blue sigue activa mientras preparas Green. Un canario dirige una parte del tráfico a Green. Un alias Lambda `live` permite cambiar y revertir sin modificar la interfaz.

```text
Navegador → API Gateway → alias live ─┬→ Versión 1 (Blue) 90%
                                     └→ Versión 2 (Green) 10%
```

Parte de Básico: sin cambios en `simplechat/`, con Nova Lite y `No changes.` en el plan. Haz 2-1 antes de 2-2. Guarda, revisa y aplica `day7.tfplan` en cada etapa. Comparte solo planes censurados.

#### 2-1 — Haz el cambio y la reversión

1. Añade `publish = true` en `aws_lambda_function.chat`, crea `lambda_alias.tf` y añade las variables y la salida. En `api_gateway.tf` ajusta la `uri` a `aws_lambda_alias.live.invoke_arn` y añade `qualifier = aws_lambda_alias.live.name` a `aws_lambda_permission.api_gateway`.

```hcl
resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.chat.function_name
  function_version = coalesce(var.stable_version, aws_lambda_function.chat.version)

  # Envía tráfico a la versión más reciente solo si canary_weight es mayor que cero.
  dynamic "routing_config" {
    for_each = var.canary_weight > 0 ? [1] : []
    content {
      additional_version_weights = {
        (aws_lambda_function.chat.version) = var.canary_weight
      }
    }
  }

  lifecycle {
    precondition {
      condition     = var.canary_weight == 0 || (var.stable_version != null && var.stable_version != aws_lambda_function.chat.version)
      error_message = "Si canary_weight es mayor que cero, usa una versión anterior en stable_version."
    }
  }
}
```

```hcl
variable "stable_version" {
  description = "Versión principal (Blue) del alias live. null usa la versión más reciente."
  type        = string
  default     = null
}

variable "canary_weight" {
  description = "Fracción que se envía a la última versión (Green), mayor o igual que 0 y menor que 1."
  type        = number
  default     = 0

  validation {
    condition     = var.canary_weight >= 0 && var.canary_weight < 1
    error_message = "canary_weight debe ser mayor o igual que 0 y menor que 1."
  }
}

output "chat_lambda_latest_version" {
  value = aws_lambda_function.chat.version
}
```

Espera 3 creaciones, 3 cambios y 2 eliminaciones por reemplazos. Verifica `terraform output chat_lambda_latest_version` y que el chat responde. Adapta los números que siguen a tus versiones reales. Si aparece 500 al aplicar, espera 1–2 minutos.

2. Antes de Green registra criterios (cero errores, latencia de hasta el doble de Blue y respuestas completas y pertinentes). Decide qué harás con menos de tres muestras.
3. Cambia el valor existente del modelo y añade las dos líneas. Conserva `allowed_account_ids`. Evita duplicar `model_id` (`Attribute redefined`). Espera dos cambios y cero creaciones o eliminaciones.

```hcl
model_id       = "us.amazon.nova-micro-v1:0" # Sustituye la línea existente.
stable_version = "1"                         # Usa el número verificado en el paso 1.
canary_weight  = 0.1
```

4. Invoca 30 veces y cuenta `ExecutedVersion`:

```bash
FN=$(terraform output -raw chat_lambda_function_name)
for i in $(seq 1 30); do
  aws lambda invoke --function-name "${FN}:live" \
    --cli-binary-format raw-in-base64-out \
    --payload '{"body":"{\"message\":\"Hello\",\"conversationHistory\":[]}"}' \
    --query ExecutedVersion --output text /dev/null
done | sort | uniq -c
```

```bash
aws logs tail "/aws/lambda/${FN}" --since 10m \
  --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT ?Error'
```

Compara los modelos y `REPORT Duration` de cada versión, excluyendo `Init Duration`. Al 10% suelen llegar 1–6 solicitudes de 30. Repite si faltan muestras. Decide con los criterios del punto 2.

5. Pon `stable_version = "2"` y `canary_weight = 0`. Revisa el cambio del alias y que desaparece `routing_config`; luego verifica que todo llega a 2.
6. Vuelve a `stable_version = "1"` y mide el tiempo. La versión 1 conserva Nova Lite aunque el ajuste diga Nova Micro. Corregir el código crea otra versión y mantiene el alias en Blue.
7. Simula el desajuste al cambiar un alias mediante CLI. Decide si debes alinear el código con AWS o AWS con el código, y documenta la reconciliación.

```bash
aws lambda update-alias --function-name "${FN}" --name live --function-version 2
terraform plan
```

#### 2-2 — Usa un agente con aprobación humana

Repite el flujo con Copilot, Gemini CLI o Claude Code, con aprobación manual. Detén al agente antes de aplicar, después del canario y antes del cambio o reversión. Revisa cuenta anonimizada, cambios y reemplazos; luego conteos, errores, latencia y recomendación; y por último plan y tráfico real. Cambia la modificación Green y los criterios respecto de 2-1.

```text
Ayúdame a desplegar simplechat con Blue/Green mediante el alias live. Trabaja en simplechat/terraform y sigue la sección 2-1 de lectures/07/problem.md.

Cambio Green: <ejemplo: fijar maxTokens en 16 para que se trunque una respuesta>
Criterios: <ejemplo: cero errores, latencia como máximo el doble de Blue, sin truncamiento según stopReason>

Detente y presenta un informe antes de aplicar Green, después del canario y antes de aplicar el cambio o la reversión. Espera mi aprobación explícita. Muestra el plan y una tabla con conteos, errores y latencias por versión y una recomendación razonada. Aplica solo el archivo de plan aprobado, sin -auto-approve. Evita terraform destroy, comandos de estado, force-unlock y cambios de configuración de AWS. Edita solo terraform.tfvars y los archivos necesarios. Omite IDs, correos y tokens. Si encuentras algo inesperado, detente y pregunta.
```

El agente usa tus permisos. Lee los comandos y salidas antes de aprobar. Un límite de 16 tokens puede truncar una respuesta típica de 30–50 aunque las llamadas no fallen. Comprueba texto y `stopReason`. Anota agente, instrucciones, informes, decisiones, errores y diferencias con 2-1.

### Entrega

En [answer.md](answer.md) registra el nivel alcanzado, trabajo, resultados y dudas. Distingue el uso de IA de lo que verificaste. Haz push a `lec07`.

## Referencias

- [Flujo Terraform](https://developer.hashicorp.com/terraform/intro/core-workflow) · [S3](https://developer.hashicorp.com/terraform/language/backend/s3) · [Proveedor AWS](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS CLI SSO](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html) · [Precios Bedrock](https://aws.amazon.com/bedrock/pricing/) · [Secrets Manager](https://docs.aws.amazon.com/secretsmanager/latest/userguide/create_secret.html)
- [Gemini](https://ai.google.dev/gemini-api/docs/text-generation) · [Límites Gemini](https://ai.google.dev/gemini-api/docs/rate-limits)
- [Versiones Lambda](https://docs.aws.amazon.com/lambda/latest/dg/configuration-versions.html) · [Alias ponderados](https://docs.aws.amazon.com/lambda/latest/dg/configuring-alias-routing.html) · [Recurso alias](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_alias)
- [Reconstruir Codespaces](https://docs.github.com/en/codespaces/developing-in-a-codespace/rebuilding-the-container-in-a-codespace)
