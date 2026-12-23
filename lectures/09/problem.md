# Clase 09 — Práctica y tarea para ejecutar open-quri y comparar las respuestas tras un cambio en el prompt del sistema

## Objetivos

Recorre a pequeña escala las cuatro etapas de mejora de la clase 09. Recopila y clasifica respuestas, plantea una hipótesis sobre la causa, elige un cambio mínimo y compara los resultados antes y después. Al terminar podrás hacer lo siguiente.

- Ejecutar open-quri en tu equipo o en Codespaces y comprobar que responde.
- Leer la traza en la terminal y consultar los fragmentos en los que se apoya la respuesta.
- Modificar un solo punto del prompt del sistema.
- Repetir la misma pregunta y comparar las respuestas.

[open-quri](https://github.com/matsuolab/open-quri) es el repositorio público basado en Quri, el chatbot que responde preguntas del curso. Usa tu equipo o GitHub Codespaces. Si puedes configurar el entorno local, te dará más estabilidad durante la práctica y la tarea. Solo se entrega la tarea. Como en las clases anteriores, completa `lectures/09/answer.md` en tu fork del repositorio del curso y abre una solicitud de incorporación de cambios (PR). Puedes reutilizar las preguntas y los cambios de la práctica.

Elige OpenAI o Gemini para generar las respuestas. Quri (quri.omnicamp.us) usa modelos de OpenAI. Si aceptas el coste de la API, usa OpenAI. Para trabajar dentro de la cuota gratuita, usa la clave de la API de Gemini registrada en la clase 01.

## Material necesario

Ejecuta open-quri y entrega la tarea en el repositorio del curso.

| Elemento | Ubicación | Función |
|---|---|---|
| open-quri | Tu equipo o un Codespace de tu fork | Agente e interfaz para responder preguntas |
| Índice del curso | `apps/demo-api/data/index.sqlite` en open-quri | Material de búsqueda. Extrae el ZIP distribuido para obtener este archivo. |
| Trazas | Terminal de `pnpm dev` y `apps/demo-api/data/traces.jsonl` en open-quri | Búsquedas, fragmentos y evidencias de cada pregunta |
| Prompt del sistema | `_ANSWER_RULES` en `packages/chat-core/src/quri_chat_core/infrastructure/pydantic_ai_engine.py` de open-quri | Reglas para redactar las respuestas. Las modificarás en el STEP 3. |
| Entrega | [lectures/09/answer.md](answer.md) en este repositorio del curso | Registra los resultados de la tarea. |

El índice contiene los materiales en japonés de las clases 01–08 y los materiales comunes del curso `aie-2026` de Quri (quri.omnicamp.us). Se distribuyen por separado del repositorio open-quri, en una carpeta de acceso exclusivo para estudiantes.

- [Índices del curso en Google Drive](https://drive.google.com/drive/folders/1kOOZ3clEJuBNbzxcH8nkg7p2XpcSaYOi)

| ZIP | Cuándo usarlo |
|---|---|
| `aie-index-openai.zip` | Con una clave de la API de OpenAI. Usa modelos de OpenAI como Quri (quri.omnicamp.us) y genera cargos. |
| `aie-index-gemini.zip` | Con la clave de la API de Gemini de la clase 01 para usar la cuota gratuita. |

## Práctica (40 minutos)

Calcula unos 38 minutos desde la preparación hasta el STEP 4.

### Preparación — Configurar open-quri (unos 5 minutos)

Elige tu equipo (A) o Codespaces (B). Recomendamos A si puedes configurar el entorno local. Podrás seguir con la tarea sin tener que detener un Codespace ni controlar las horas gratuitas disponibles.

#### Preparación A — En tu equipo

Si terminas antes de la clase, podrás empezar por el STEP 1. Estos pasos se probaron en macOS. En Windows, síguelos dentro de WSL.

1. Instala estas herramientas o comprueba sus versiones.
   - Node.js 24. La salida de `node -v` debe empezar por `v24`.
   - pnpm 10. Ejecuta `corepack enable` con Corepack, incluido en Node.js.
   - [uv](https://docs.astral.sh/uv/getting-started/installation/) 0.12.10 o posterior. Compruébalo con `uv --version`. uv instala Python 3.13 automáticamente.
2. Clona open-quri e instala las dependencias.

```bash
git clone https://github.com/matsuolab/open-quri.git
cd open-quri
pnpm install --frozen-lockfile --filter 'learning-app...'
uv sync --frozen --package quri-demo-api
```

3. Copia la configuración de ejemplo para crear `apps/demo-api/.env`.

```bash
cp apps/demo-api/.env.example apps/demo-api/.env
```

4. Abre `apps/demo-api/.env` en el editor, configura el modelo y guarda el archivo. Git lo ignora.
   - **OpenAI** — Escribe tu clave de la API de OpenAI después de `OPENAI_API_KEY=`. Comprueba que `ANSWER_AGENT_MODEL_NAME` valga `gpt-5.6-luna` y corrígelo si hace falta.
   - **Gemini** — Sustituye las tres primeras líneas, desde `LLM_PROVIDER=openai` hasta la línea de `ANSWER_AGENT_MODEL_NAME=`, por estas tres. Reemplaza `...` por tu clave de Gemini de la clase 01.

```text
LLM_PROVIDER=gemini
GEMINI_API_KEY=...
ANSWER_AGENT_MODEL_NAME=gemini-3.5-flash-lite
```

5. Descarga de Google Drive el ZIP correspondiente y extráelo en `apps/demo-api/`. El ejemplo usa OpenAI. Para Gemini, usa `aie-index-gemini.zip`. Ajusta la ruta a la ubicación de la descarga.

```bash
unzip ~/Downloads/aie-index-openai.zip -d apps/demo-api
```

Cuando exista `apps/demo-api/data/index.sqlite`, pasa al STEP 1.

#### Preparación B — En Codespaces

Crear el Codespace lleva varios minutos. Inicia el proceso durante la explicación.

1. Abre [matsuolab/open-quri](https://github.com/matsuolab/open-quri) y pulsa **Fork** arriba a la derecha para crear un fork en tu cuenta.
2. En **Secrets** de [Settings → Codespaces](https://github.com/settings/codespaces), registra los secretos. En ambos casos selecciona tu nuevo fork de open-quri en **Repository access**. Mantén las claves fuera del código y de los commits.
   - **OpenAI** — Con **New secret**, añade `OPENAI_API_KEY` con tu clave de la API de OpenAI y `ANSWER_AGENT_MODEL_NAME` con el valor `gpt-5.6-luna`.
   - **Gemini** — Edita `GEMINI_API_KEY` de la clase 01, añade tu fork en **Repository access** y guarda.
3. En el fork de open-quri, selecciona **Code → Codespaces → Create codespace on main**. Se abrirá VS Code en el navegador y se instalarán las dependencias. Espera a que vuelva el indicador de la terminal.
4. **Solo para Gemini** — En el explorador de la izquierda, crea `apps/demo-api/.env` y guarda estas dos líneas. Git ignora el archivo.

```text
LLM_PROVIDER=gemini
ANSWER_AGENT_MODEL_NAME=gemini-3.5-flash-lite
```

5. Descarga el ZIP del proveedor desde Google Drive y arrástralo a `apps/demo-api/` en el explorador. Ejecuta este comando para extraerlo. Si usas Gemini, cambia el nombre del ZIP de OpenAI por `aie-index-gemini.zip`.

```bash
cd apps/demo-api && unzip aie-index-openai.zip && cd ../..
```

La preparación termina cuando existe `apps/demo-api/data/index.sqlite`.

- Si hiciste el paso 2 después de crear el Codespace, selecciona **Codespaces → Stop Current Codespace** abajo a la izquierda y vuelve a abrirlo desde el fork.
- Si usas Gemini y omites `.env`, `LLM_PROVIDER` conserva el valor predeterminado `openai`. La aplicación buscará una clave de OpenAI y, si falta, arrancará en modo simulado.
- Si el ZIP y `LLM_PROVIDER` no coinciden, el arranque se interrumpe por una discrepancia entre los modelos de embeddings.

### STEP 1 — Iniciar la aplicación y enviar una pregunta (unos 10 minutos)

**Objetivo** — enviar una pregunta desde la interfaz y obtener una respuesta.

1. Ejecuta `pnpm dev`. Busca el mensaje de inicio de `demo-api` en `http://localhost:8001` y de `learning-app`. Comprueba que indique `LLM_PROVIDER=openai` o `LLM_PROVIDER=gemini` según corresponda.
2. En tu equipo, abre http://localhost:5173 en el navegador. En Codespaces, abre el puerto 5173 desde **Ports** si la página no se abre sola.
3. Envía una pregunta sobre el material y comprueba que recibes una respuesta.
4. Lee lo que aparece entre `--- trace ---` y `--- end trace ---` en la terminal de `pnpm dev`.

La traza muestra los cuatro elementos que ya viste con `--trace` en las clases 03, 05 y 06 (pregunta, búsqueda, fragmentos recuperados y respuesta con citas), además del registro de evidencias.

| Línea | Información |
|---|---|
| `[question]` | La pregunta enviada |
| `[tool call]` | La llamada de búsqueda y los términos enviados (`query`) |
| `[tool return]` | Número de fragmentos y, para cada uno, ID, título del material, tipo de búsqueda, puntuación y extracto |
| `[answer basis]` | Tipo de respuesta declarado por el modelo, por ejemplo `grounded` si se apoya en los materiales, número de fragmentos usados y motivo de descarte de cada ID excluido |
| `[citations]` | Fuentes mostradas en la interfaz |
| `[answer]` | Longitud de la respuesta en caracteres, segundos transcurridos y número de tokens |
| `[versions]` | Nombre del modelo y hash del prompt del sistema (`prompt=`) |

`apps/demo-api/data/traces.jsonl` guarda la misma información, una línea por pregunta.

### STEP 2 — Enviar tres preguntas y tomar notas (unos 9 minutos)

**Objetivo** — tener una valoración (○, △ o ×) y una nota breve para cada respuesta.

1. Formula tres preguntas cuyas respuestas puedas comprobar en los materiales.
2. Envíalas de una en una, lee las respuestas y asigna ○, △ o ×.
3. Revisa las trazas. ¿Se recuperaron los fragmentos necesarios? ¿Se descartó algún ID en el registro de evidencias?
4. Anota brevemente dónde crees que se originó el problema.

Varía el tipo de pregunta siguiendo estos ejemplos.

| Enfoque | Pregunta |
|---|---|
| Procedimiento o comando | ¿Qué comando uso para volver a crear la rama de la práctica? |
| Varias clases | ¿En qué se diferencian las prácticas de las clases 03 y 05? |
| Cifras o plazos | ¿Cuándo vence la tarea? |
| Condiciones | ¿En qué casos se considera completada la tarea? |

- Las tres respuestas pueden recibir ○. En ese caso, explica con los fragmentos por qué fueron acertadas.
- Incluye una pregunta sobre procedimientos o comandos para el STEP 3.

### STEP 3 — Cambiar un punto del prompt del sistema y repetir la pregunta (unos 10 minutos)

**Objetivo** — conservar dos respuestas a la misma pregunta, una anterior y otra posterior al cambio.

1. Abre este archivo en open-quri. `_ANSWER_RULES` es el prompt del sistema que determina cómo se redactan las respuestas. En Codespaces, abre otra terminal aparte de la de `pnpm dev` y escribe `code` seguido de la ruta.

```text
packages/chat-core/src/quri_chat_core/infrastructure/pydantic_ai_engine.py
```

2. Busca `"If only partial or indirect evidence exists in the materials, hedge your answer "`. La línea siguiente es `"and separate the material-grounded part from the general-knowledge supplement.\n"`. Entre `supplement.` y `\n"`, inserta un espacio normal y añade la siguiente frase en inglés en la misma línea, dentro de las comillas (`"`). Al guardar, demo-api se reiniciará automáticamente.

```text
Even when the materials support most of the answer, label any step, command, or recommendation that does not appear in the retrieved materials as a general-knowledge supplement.
```

La frase pide indicar como complemento de conocimiento general todo paso, comando o recomendación que no figure en los materiales recuperados, aunque estos respalden gran parte de la respuesta.

3. Abre un hilo nuevo y repite literalmente una pregunta del STEP 2. Elige una en la que anotaste que la respuesta añadía información ausente de los fragmentos. Si no hubo ninguna, usa la pregunta sobre procedimientos o comandos.
4. Compara las respuestas de antes y después. Comprueba también que cambió `prompt=` en la línea `[versions]` de la traza.

- El hilo nuevo evita que la conversación anterior influya en la respuesta.
- Registra lo que observes, incluso si la respuesta sigue igual o el exceso de etiquetas dificulta la lectura.

### STEP 4 — Detener open-quri (unos 4 minutos)

**Objetivo** — conservar los resultados y detener open-quri y, si corresponde, el Codespace.

1. Guarda las preguntas, valoraciones, notas, las dos respuestas del STEP 3 y sus valores de `prompt=`. Puedes reutilizarlos en `answer.md`.
2. Si modificaste el archivo en el STEP 3, deshaz el cambio y guarda.
3. Pulsa **Ctrl+C** en la terminal de `pnpm dev`. En Codespaces, selecciona también **Codespaces → Stop Current Codespace** abajo a la izquierda.

Solo se entrega la tarea. Puedes completar los pasos pendientes durante el tiempo dedicado a la tarea.

### Solución de problemas

Si el problema persiste, comunica en el chat del curso los síntomas y el mensaje que aparece.

| Síntoma | Solución |
|---|---|
| El Codespace no termina de crearse | Recarga la página. Si persiste, vuelve a crear el Codespace. |
| Modo simulado en tu equipo | Comprueba `LLM_PROVIDER`, la clave (`OPENAI_API_KEY` o `GEMINI_API_KEY`) y `ANSWER_AGENT_MODEL_NAME` en `apps/demo-api/.env`. Verifica que exista `apps/demo-api/data/index.sqlite`. Si `uv --version` es anterior a 0.12.10, ejecuta `uv self update`. Las versiones antiguas también pueden activar este modo. |
| Modo simulado en Codespaces | Revisa **Repository access** del secreto para tu fork de open-quri, `LLM_PROVIDER` en `apps/demo-api/.env` para Gemini y la ubicación del índice, `apps/demo-api/data/index.sqlite`. Tras modificar un secreto, detén y vuelve a abrir el Codespace. |
| Error de modelo de embeddings al iniciar | Haz coincidir el ZIP con `LLM_PROVIDER`. Usa `aie-index-gemini.zip` para Gemini o `aie-index-openai.zip` para OpenAI. |
| No se abre el puerto 5173 | Comprueba que se ejecute `pnpm dev` y, en Codespaces, revisa el reenvío en **Ports**. |
| `pnpm install` indica que la versión de Node.js es incompatible | Comprueba que `node -v` muestre `v24`. Si usas nvm, ejecuta `nvm use` en open-quri. El archivo `.nvmrc` indica 24. |
| Error 429 o 503 | 429 indica un límite de solicitudes, por ejemplo en el plan gratuito de Gemini. 503 indica sobrecarga. Espera un minuto y repite la pregunta. Si persiste el 503, espera más. |
| No hay respuesta tras el STEP 3 | Lee el error en la terminal. Comprueba que la frase esté dentro de las comillas, corrige y guarda. |
| La respuesta sigue igual | Revisa `prompt=` en la traza. Si no cambió, comprueba que guardaste el archivo. |
| La traza no aparece en la terminal | Busca `QURI_TRACE=0` en `.env`, quita ese ajuste y reinicia. |

## Tarea — Completa un nivel

Elige uno de los tres niveles.

| Nivel | Actividad |
|---|---|
| Básico | Prepara al menos 10 preguntas, valora las respuestas con ○, △ o ×, clasifica los fallos y cuenta los casos de cada categoría. |
| Implementación | Completa el nivel básico con al menos 20 preguntas. Elige una categoría, lee juntos sus casos y formula una hipótesis. Haz un cambio y compara dos casos antes y después. |
| Avanzado | Reduce el tiempo o el coste manteniendo la calidad. Haz el nivel básico con al menos 20 preguntas, aplica un cambio y compara todas las preguntas. Comprueba si bajan los segundos o los tokens sin aumentar las ×. |

Reutiliza el entorno de la práctica. Si mantienes la misma configuración de open-quri y el mismo modelo, puedes contar las tres preguntas y notas del STEP 2. El cambio y la comparación del STEP 3 también pueden servir como el único cambio de Implementación o Avanzado.

Con la cuota gratuita de Gemini, envía unas dos preguntas por minuto. Puedes repartirlas entre varios días, ya que el límite diario se restablece. Repite las preguntas que dieron error porque no dejan traza.

### Básico

Recopila y clasifica las respuestas con la configuración original.

1. Prepara al menos 10 preguntas cuyas respuestas puedas verificar en los materiales.
2. Envíalas de una en una y valora cada respuesta con ○, △ o ×.
3. Lee la traza y toma una nota breve. En Quri (quri.omnicamp.us), donde no se ven las trazas, usa la respuesta y las fuentes citadas.
4. Agrupa las notas en categorías y cuenta los casos de cada una.

- Puedes hacer solo el nivel básico en Quri (quri.omnicamp.us). Si vas a hacer Implementación o Avanzado, usa open-quri desde el principio. Comparar dos entornos con modelos, índices y prompts distintos impide aislar el efecto del cambio.
- Cuantas más preguntas hagas, más fácil será comparar las frecuencias.

### Implementación

Formula una hipótesis, cambia un solo elemento y compara.

1. Completa el nivel básico en open-quri con al menos 20 preguntas. Elige una categoría según la frecuencia y la gravedad.
2. Lee todos sus casos. Explica en qué etapa podría estar la causa (búsqueda, fragmentos recuperados, generación de la respuesta, etc.) y qué evidencia respalda tu hipótesis.
3. Aplica un solo cambio coherente con tu hipótesis, por ejemplo en el prompt del sistema o la configuración de búsqueda. Puedes repetir el STEP 3 si encaja.
4. Repite una pregunta de la categoría elegida y otra que recibió ○. Compara el antes y el después de ambas.

El caso con ○ permite detectar si el cambio perjudicó otra respuesta.

### Avanzado

Usa open-quri para reducir el tiempo o el coste sin perder calidad.

1. Haz el nivel básico con al menos 20 preguntas y guarda las valoraciones y trazas iniciales.
2. Cambia una sola cosa. Elige un modelo más económico, recupera menos fragmentos o acorta el prompt del sistema.
3. Repite todas las preguntas. Compara los totales de ○, △ y ×, los segundos y los tokens de entrada y salida de las trazas.
4. Indica si disminuyeron los segundos o los tokens sin aumentar las ×. Si el ahorro vino acompañado de más ×, regístralo también.

Usa `jq` para sumar los segundos y los tokens de `apps/demo-api/data/traces.jsonl`.

```bash
jq -s '{"Preguntas": length, "Segundos": (map(.elapsed_s) | add), "Tokens de entrada": (map(.usage.input_tokens) | add), "Tokens de salida": (map(.usage.output_tokens) | add)}' apps/demo-api/data/traces.jsonl
```

- Para separar las mediciones, copia `traces.jsonl` con otro nombre antes del cambio. Vacía el archivo original antes de repetir las preguntas.
- Como en Implementación, aplica un solo cambio. Si cambias el modelo y el número de fragmentos a la vez, no sabrás cuál influyó.

### Entrega de la tarea

1. En tu fork de este repositorio del curso, elige **Sync fork → Update branch** y abre Codespaces como en las clases anteriores. Crea la rama `lec09` en la terminal.

```bash
git switch main
git pull --no-rebase
git switch -c lec09
```

2. En `lectures/09/answer.md`, indica el entorno, el modelo, las preguntas, las valoraciones y las categorías de fallos con sus cantidades. Para Implementación y Avanzado, completa también la comparación. En «Tarea» incluye el nivel, la hipótesis (Implementación y Avanzado), los resultados, las observaciones y las dudas.
3. Haz commit y push. En GitHub abre una PR de `lec09` a `main` dentro de tu fork. Comprueba que tu fork sea el repositorio base.

```bash
git add -A
git commit -m "Tarea de la clase 09"
git push -u origin lec09
```

- Si `git switch main` se detiene por cambios pendientes, haz commit en la rama anterior y vuelve a intentarlo.
- Si aparece `a branch named 'lec09' already exists`, ejecuta `git switch lec09`.

El plazo habitual es una semana a partir de la clase. Puedes usar herramientas de IA. Describe lo que verificaste personalmente.

## Referencias

- [open-quri](https://github.com/matsuolab/open-quri)
- [Husain & Shankar (2026), Evals FAQ — análisis de errores](https://hamel.dev/blog/posts/evals-faq/)
- [Claves de la API de OpenAI](https://platform.openai.com/api-keys)
- [Límites de solicitudes de la API de Gemini](https://ai.google.dev/gemini-api/docs/rate-limits)
- [Secretos de GitHub Codespaces](https://docs.github.com/en/codespaces/managing-your-codespaces/managing-your-account-specific-secrets-for-github-codespaces)
