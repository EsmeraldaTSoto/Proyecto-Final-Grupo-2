# Billify

App Android para emitir facturas electrónicas en la DGII, gestionar clientes y productos, consultar facturas con mapa, PDF y dashboard.

**Grupo 2 G-Tech · Proyecto Final de Aplicaciones Móviles**

## Equipo

| Rol | Responsable | Matrícula | Alcance |
|-----|-------------|-----------|---------|
| 1. Capitán / líder técnico | Ana Santana | 2024-2153 | core, tema, router, APK |
| 2. Cuenta, sesión y perfil | Esmeralda Soto | 2024-1861 | auth, profile, company |
| 3. Clientes, productos y noticias | Jared Ramirez | 2025-1207 | clients, products, news |
| 4. Emisión: flujo y totales | Darwin Perez | 2022-2009 | invoicing/presentation |
| 5. Emisión: GPS, envío y estado + dashboard | Roman Desangles | 2024-0020 | invoicing/data, invoicing/domain, dashboard |
| 6. Mis facturas | Yassil Del Orbe | 2024-2536 | invoices |
| 7. Comunidad y verificación | Elian Ramirez | 2019-7587 | forum, videos, qr_verification |

## Requisitos

- Flutter 3.47.8 (stable) con Dart 3.13.7.

## Cómo ejecutar

    git clone https://github.com/EsmeraldaTSoto/Proyecto-Final-Grupo-2.git
    cd Proyecto-Final-Grupo-2
    flutter pub get
    flutter run

Clonen fuera de cualquier otro proyecto Flutter. No ejecuten `flutter create`.

## Reglas de trabajo

- Cada integrante edita solo su carpeta en `lib/features/`. 
- En `invoicing`, el rol 4 edita `presentation/` y el rol 5 edita `data/` y `domain/`.
- Los cambios en `lib/core/` y `pubspec.yaml` pasan por el rol 1.
- Ramas: `feature/<módulo>-<tarea>`. Commits con Conventional Commits.
- Todo PR lo revisa alguien de otro módulo.
- El token nunca va en el código ni en el repositorio.
## Arquitectura
<img width="9370" height="6175" alt="diagram" src="https://github.com/user-attachments/assets/15fce465-68d1-4e91-b98f-6f1b8c70519c" />
