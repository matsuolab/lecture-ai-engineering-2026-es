# Clase 08 — Práctica y tarea: registrar cambios y aplicar un control de calidad

## Objetivos

Registra cada evaluación en MLflow junto con el modelo, las instrucciones, los datos de referencia, las herramientas y la versión del conjunto de evaluación. Usa el control de calidad para detectar una regresión que las pruebas no ven y compara ejecuciones y trazas para explicar dónde falló el cambio. Trabaja desde GitHub Codespaces en tu fork. Usa la clave Gemini de la clase 01. MLflow funciona en Codespaces sin otra cuenta.

## Control de calidad y línea base

`app/gate.py` detiene cambios que no cumplen el estándar antes de integrarlos. Primero ejecuta la etapa 0: pruebas y diferencias de configuración respecto de la línea base, sin llamar a un LLM. Si pasa, la etapa 1 genera respuestas para tres casos de regresión (dos o tres respuestas del modelo y búsqueda por caso) y las comprueba mediante código. Un caso fallido detiene el cambio.

Las reglas exigen una cita con clase y página, una llamada a `search_materials`, una búsqueda sin `error` y una cita de la clase esperada. Comprueban el formato y la búsqueda. Para evaluar el significado, consulta la clase 04.

La línea base incluye la huella inicial de esta versión y, bajo `japanese_reference`, las tres mediciones del profesor en japonés. Compara mediciones en el mismo idioma usando tu ejecución de STEP 1.

## Archivos

- [app/gate.py](../../app/gate.py) ejecuta el control y registra los resultados en MLflow. Se modifica en Implementación.
- [Casos de regresión](../../data/eval/lec08_regression.jsonl): una pregunta de cada clase 01–03. [Configuración](../../data/eval/lec08_gate.json): versión y reglas. [Línea base](../../data/eval/lec08_baseline.json): huella y mediciones de referencia.
- [app/agent.py](../../app/agent.py): elimina una línea en STEP 2 y restáurala en STEP 3.
- [gate.yml](gate.yml): plantilla de GitHub Actions para el nivel avanzado.

## Práctica (30 minutos)

La preparación y STEP 1–4 tardan unos 23 minutos.

### Preparación — Crea lec08 (3 min)

En tu fork, selecciona **Sync fork → Update branch** si aparece. En Codespaces ejecuta:

```bash
git switch main
git pull --no-rebase
git switch -c lec08
uv sync --frozen
```

La primera descarga de MLflow tarda unos 40 segundos. Comprueba que muestra `3.18.0`.

```bash
uv run --with mlflow==3.18.0 python -c "import mlflow; print(mlflow.__version__)"
```

Guarda tus cambios previos en un commit. Si ya existe la rama usa `git switch lec08`. Ante un conflicto en el pull, usa `git merge --abort` y parte de la etiqueta.

#### Empezar desde la etiqueta si quedó trabajo anterior

```bash
git fetch -f https://github.com/matsuolab/lecture-ai-engineering-2026-es.git tag lec08-start
git switch -c lec08 lec08-start
uv sync --frozen
```

Sirve también si hay conflictos en Sync fork. Mantén tus commits dejando **Discard commits** sin usar.

### STEP 1 — Ejecuta y registra la referencia (6 min)

```bash
uv run --with mlflow==3.18.0 python -m app.gate
```

Resultado ilustrativo; tiempos y respuestas pueden variar.

```text
[decision] Todos los casos de regresión pasaron.
```

En `[config]`, los 12 caracteres de `instructions` identifican `INSTRUCTIONS` en `app/agent.py`. Un carácter distinto cambia la huella. Revisa las diferencias iniciales. Si proceden de una tarea anterior, puedes continuar.

Abre otra terminal con **+**, inicia MLflow e introduce los siguientes comandos de práctica en la primera terminal.

```bash
uv run --with mlflow==3.18.0 mlflow server --backend-store-uri sqlite:///.cache/mlflow/mlflow.db --port 5000
```

Cuando aparezca `Uvicorn running on http://127.0.0.1:5000`, usa **Open in Browser** o el icono del globo en **Ports**. En el experimento `lec08-gate` abre tu ejecución. Lee Parameters (`model`, `model_version`, `instructions_sha`, `tools_sha`, `index_sha`, `embedding_model`, `rag_top_k`, `eval_set`, `eval_set_sha`, `judge`) y Metrics (`pass_rate`, `citation_rate`, `requests_per_question`, tokens y latencia media, mediana y máxima). En una traza, comprueba `lecture`, `page` y, si está disponible, `citation` en los resultados de `search_materials`.

```text
Agent.run_sync          (ejecución del agente)
  Agent.run
    GoogleModel.request (el modelo pide buscar)
    search_materials    (devuelve clase y página)
    GoogleModel.request (el modelo redacta la respuesta)
```

### STEP 2 — Provoca una regresión y analiza la causa (8 min)

Elimina solo esta línea de `INSTRUCTIONS` en `app/agent.py`:

```text
- Usa el campo `citation` para indicar la fuente de cada evidencia cuando esté disponible. Si falta, indica la sesión y la página. Distingue entre ejemplos, respuestas incorrectas y especificaciones antiguas presentes en los materiales.
```

```bash
git diff app/agent.py
uv run pytest -q
```

Las pruebas con un modelo de prueba determinista pueden pasar aunque el modelo real deje de citar. Ejecuta el control y comprueba el código de salida.

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name no-citations
echo $?
```

```text
[decision] Fallaron 3 casos de regresión. El control detuvo el cambio. (código de salida 1)
```

0 indica éxito y 1 una regla o prueba fallida. Sin la instrucción, las citas pueden faltar o cambiar de formato. El control reconoce las etiquetas entregadas y formatos como `Lecture 2 · PDF p.52`. Una página suelta es insuficiente. Compara `instructions_sha` y `citation_rate` de STEP 1 y `no-citations` en MLflow. Si la traza contiene resultados pero la respuesta omite citas, el fallo se ubica en la generación de la respuesta.

### STEP 3 — Restaura la instrucción y vuelve a ejecutar (3 min)

```bash
git restore app/agent.py
git diff app/agent.py
```

Un diff vacío confirma la restauración desde la versión del curso. Si tenías otras ediciones intencionales, vuelve a poner solo la línea eliminada.

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name restored
```

Compara con STEP 1. En el punto de partida del curso las huellas coinciden de nuevo. Si la salida varía, inspecciona el caso fallido y repite.

### STEP 4 — Entrega y detén Codespaces (3 min)

Registra los resultados en [answer.md](answer.md):

```text
- STEP 1 y 3 pasaron. STEP 2 falló en citas y clase esperada. Cambió instructions_sha y la búsqueda siguió devolviendo páginas.
```

```bash
git add -A
git commit -m "Lecture 08 exercise"
git push -u origin lec08
```

Abre un PR de `lec08` a `main` dentro de tu fork. Entrega lo que completaste y continúa en la misma rama. Git ignora los registros locales de MLflow. Pulsa **Ctrl+C** en la terminal de MLflow y elige **Stop Current Codespace**.

### Problemas frecuentes

- Si el límite de solicitudes persiste tras reintentos de 30 segundos, espera un minuto y repite. Si falta la clave, registra el secreto de Codespaces y reinicia.
- Si no se encuentra MLflow, añade `--with mlflow==3.18.0` después de `uv run`. Si no ves las ejecuciones, inicia el servidor desde la raíz del repositorio con `--backend-store-uri sqlite:///.cache/mlflow/mlflow.db`.
- Si aparece `Address already in use`, detén el servidor anterior con **Ctrl+C** en su terminal y vuelve a iniciarlo. Para dejarlo en marcha, usa `--port 5001` y abre el puerto 5001 en **Ports**.
- La terminal del servidor queda ocupada mientras se ejecuta MLflow. Selecciona la terminal original en la lista de la derecha para ejecutar los demás comandos.
- Si falta `app.gate`, actualiza `main`, cambia a `lec08` e integra `main`. En etapa 0 informa de la prueba fallida. En etapa 1 revisa el extracto y la traza, y comunica el error si se repite.

## Tarea — Completa un nivel

### Básico — Evalúa el modelo alternativo

Cambia solo `AIE_MODEL`. Tres rondas son nueve preguntas.

```bash
AIE_MODEL=gemini-3.1-flash-lite uv run --with mlflow==3.18.0 python -m app.gate --repeat 3 --name backup-model
```

Comprueba que se detecta el cambio de Modelo. Compara con STEP 1 en MLflow. Revisa `pass_rate`, `citation_rate`, `latency_sec`, `latency_sec_median`, `latency_sec_max`, `requests_per_question`, `input_tokens`, `output_tokens` y `model_version`. Los valores extremos distorsionan la media y cada modelo tiene su propio límite. Justifica si sirve como alternativa.

### Implementación — Comprueba que la búsqueda recuperó las citas

Busca el `TODO` en la función `check_answer` de `app/gate.py`. La expresión regular `CITATION` del mismo archivo ya extrae el número de la clase. Puedes tomarla como referencia para identificar las páginas.

Extrae la clase y todas las páginas de cada cita, incluidas listas como `Lecture 2 · PDF p.51, p.52`. Comprueba que están en `retrieved`, que contiene pares (clase, página mostrada). Si la paginación traducida difiere, usa la página de la cita principal. Añade al diccionario que devuelve la función una regla como `cited_pages_retrieved` y registra su etiqueta en `CHECK_NAMES`. En los ejemplos siguientes, la nueva regla debe devolver `True` para la página 52 y `False` para la 99.

```bash
uv run python -c "from app.gate import check_answer; print(check_answer('Lecture 2 · PDF traducido, p. 52', ['search_materials'], [], 2, {(2, 52)}))"
uv run python -c "from app.gate import check_answer; print(check_answer('Lecture 2 · PDF traducido, p. 99', ['search_materials'], [], 2, {(2, 52)}))"
```

```bash
uv run --with mlflow==3.18.0 python -m app.gate --name new-rule
```

Comprueba que el control completo sigue pasando. Esta regla detecta números de página inventados sin llamar de nuevo al modelo.

### Avanzado — Automatiza en GitHub Actions

1. En tu fork, sobre `lec08`, copia [gate.yml](gate.yml) a `.github/workflows/gate.yml`, haz commit y ejecuta `git pull` en Codespaces.
2. Habilita workflows si **Actions** indica que están deshabilitados. En la pantalla inicial no crees otra configuración.
3. Registra `GEMINI_API_KEY` en **Settings → Secrets and variables → Actions**. Es un secreto distinto del de Codespaces. Sin él, se ejecuta solo la etapa 0.
4. Crea una rama de prueba y elimina la misma línea que en STEP 2:

```bash
git switch -c lec08-gate-test
# Remove the same line as in STEP 2 and save app/agent.py.
git add app/agent.py
git commit -m "Remove citation instruction to test the gate"
git push -u origin lec08-gate-test
```

5. Abre un PR de `lec08-gate-test` a `lec08` dentro del mismo fork. Revisa **Details** para ver el fallo. Los PR desde otros forks no reciben el secreto. Revierte el commit y comprueba que pasa.

```bash
git revert --no-edit HEAD
git push
```

6. Cierra el PR de prueba. Si no arranca, comprueba **Settings → Actions → General → Actions permissions** y usa un commit vacío para reactivar. Registra el fallo, la recuperación y cómo la protección de ramas o CODEOWNERS podría exigir revisión del control y sus casos.

### Entrega

En [answer.md](answer.md), anota nivel, trabajo, resultados y lo que verificaste. Puedes usar IA. Sube los cambios a `lec08`.

## Referencias

- [Trazas MLflow y Pydantic AI](https://mlflow.org/docs/latest/genai/tracing/integrations/listing/pydantic_ai/) · [MLflow local](https://mlflow.org/docs/latest/self-hosting/)
- [Límites Gemini](https://ai.google.dev/gemini-api/docs/rate-limits)
- [GitHub Actions](https://docs.github.com/en/actions) · [Secretos de Actions](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets) · [CODEOWNERS](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)
