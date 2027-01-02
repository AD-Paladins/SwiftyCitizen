# Patriotic visual layer (cross-platform)

Capa visual patriótica para las tres plataformas (web + iOS + Android): una imagen del Capitolio
hecha a mano como SVG (cross-platform) más acentos de la bandera. Responde al feedback de que la web
«se ve muy simple». Dirección adoptada: **Direction B (Civic Hero)** con la **marca combinada**
(silueta plana del Capitolio dentro de un sello circular). La capa es **acento**: hereda el sistema de
temas (`design/system.md`), nunca reemplaza roles de tema.

Feature transversal. Epic: SwiftyCitizen #107. Repo canónico para este doc: `SwiftyCitizen` (iOS);
las implementaciones viven en cada repo de plataforma.

## Specs

Citas textuales del owner (verbatim, nunca resumidas).

- **S1** — «La imagen del capitolio, podrias hacerla tu mismo como SVG y asi que sea Cross para las
  tres plataformas.» → El asset es un SVG hecho a mano, único, cross-platform (iOS / Android / Web).
- **S2** — «Nos quedamos con Direction B» + «Pon a Flat silhouette dentro del Circular seal.» →
  Dirección adoptada: Direction B (Civic Hero). Marca final: la silueta plana del Capitolio dentro del
  sello circular (combinación de las opciones «Flat silhouette» + «Circular seal» de #108).
- **S3** — «me gustaria que se mantengan iguales siempre tomando como referencia la de 120px de Flat
  silhouette y el de 110px de Circular seal.» → Una sola forma idéntica a cualquier tamaño (SVG vector
  puro, un solo archivo). Referencia de proporción: 120px de la silueta plana + 110px del sello.
  Caveat honesto: por debajo de ~32px los trazos finos (anillo interno, pináculo) se aflojan; si se usa
  más chico, engrosarlos (sigue siendo un archivo).
- **S4** — Restricción de diseño (de `design/system.md` + aprobación del owner): la capa patriótica es
  **solo acento**; hereda el sistema de temas (civicNavy / paperEmerald / studyCalm, light & dark) y
  nunca reemplaza roles de tema. El asset usa `currentColor` para heredar el tema.
- **S5** — «Ya despues si queremos, podemos aplicar degradado de colores sobre las imagenes svg desde
  cada plataforma respectivamente (Hay que comprobar esto tambien).» → Aplicar gradiente de color sobre
  el SVG por plataforma = verificación futura no bloqueante. Web trivial (SVG inline + `currentColor` /
  CSS custom properties); iOS SwiftUI y Android Compose requieren un spike.

## Contrato compartido (asset)

- `design/patriotic-background/capitol-seal.svg` — **marca combinada** (silueta plana dentro del sello
  circular), un solo archivo, `currentColor`, `viewBox 0 0 200 200`. Es la fuente de verdad del asset.
- `design/patriotic-background/capitol-solid.svg` — silueta plana sola (origen de la marca).
- `design/patriotic-background/capitol.svg` — line-art original (referencia histórica).
- Paleta tricolor oficial `#BF0A30` / `#FFFFFF` / `#0A3161` + valores desaturados `#C4576B` / `#5B7BA6`
  para temas oscuros/suaves (hoja de asset/paleta en el artboard 04).

## Tasks

| ID | Specs | Route | Estado / commit |
|---|---|---|---|
| T1 | S1, S2, S3, S4 | Design bocetos + marca combinada | Hecho — #108 + artboards 01–06 + `capitol-seal.svg` |
| T2 | S1, S2, S3, S4 | Integración marca en web | Hecho — PR web #52 (rama `feat/patriotic-seal-web`) |
| T3 | S1, S2, S3, S4 | Integración iOS | Pendiente — #110 |
| T4 | S1, S2, S3, S4 | Integración Android | Pendiente — android #53 |
| T5 | S2, S4 | Capa Direction B completa (hairline tricolor + hero) | Pendiente |
| T6 | S5 | Spike degradado por plataforma | Pendiente |

## GitHub

- Epic: SwiftyCitizen **#107** — Cross - Patriotic visual layer.
- Diseño: **#108** (+ hijos iOS **#109**, android **#52**, web **#50**) — cerrado Done (Direction B +
  marca combinada elegidas por el owner).
- Implementación: iOS **#110**, android **#53**, web **#51**.
- PR web (marca): **AD-Paladins/SwiftyCitizen-Web#52**.

## Log

- **L1** (petición original del owner, verbatim): «Mi esposa me dijo que al menos para la web, se
  necesita que venga con un fondo (background), que se ve muy simple. Que deberiamos poner una imagen
  del capitolio y los colores rojo blanco y azul de la bandera. Se me hace que esto tambien es
  aplicable a las apps y los gradientes que actualmente usamos. Asi que parece sencillo pero envuelve
  algunas cosas esta nueva tarea. La imagen del capitolio, podrias hacerla tu mismo como SVG y asi que
  sea Cross para las tres plataformas. Si tienes ideas, lanzalas, confio en ti.»
- **L2** (dirección + ícono, verbatim): «Nos quedamos con Direction B, pero hay que arreglar ese icono,
  esta bastante feo. Creo que podrias hacer bastantes opciones diferentes de icono del capitolio a ver
  cual se ve mejor. El actual parecen figuras geometricas mas que capitolio.»
- **L3** (marca combinada + consistencia de tamaño, verbatim): «Me gusta bastante como se ve Flat
  silhouette y el circulo de Circular seal. Pon a Flat silhouette dentro del Circular seal. Si es SVG,
  los tamanios no deberian cambiar la forma de la imagen verdad? Veo que en 48 y 24 pixeles las
  imagenes cambian mucho. De ser posible, me gustaria que se mantengan iguales siempre tomando como
  referencia la de 120px de Flat silhouette y el de 110px de Circular seal. Ya despues si queremos,
  podemos aplicar degradado de colores sobre las imagenes svg desde cada plataforma respectivamente
  (Hay que comprobar esto tambien).»
- **L4**: Dirección A/B + 6 estilos de ícono bocetados (#108); el owner eligió Direction B y corrigió la
  premisa de escalado (las variantes 48/24px eran variantes simplificadas dibujadas a mano, no una
  limitación del SVG). Marca combinada en un solo archivo `capitol-seal.svg` (`currentColor`), forma
  idéntica a todo tamaño (artboard 06). Handoff implementado en web (PR #52). Integraciones iOS/Android
  y la capa Direction B completa quedan pendientes.