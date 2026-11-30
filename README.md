# 🏪 Mercado Local Tepic

Plataforma digital de comercio local y logística de última milla diseñada para conectar a pequeños comercios de Tepic, Nayarit con consumidores cercanos y repartidores independientes mediante un esquema de pago contra entrega en efectivo.

---

## 👥 Integrantes del Equipo

| Nombre Completo | Rol en el Proyecto | Matrícula / Control |
| :--- | :--- | :--- |
| **Roberto Alfonso Ambriz Garcia** | Arquitectura Backend & Seguridad (.NET / PostgreSQL) | `[Matrícula]` |
| **Castañeda Maciel Mia Valentina ** | Desarrollo Frontend & UI/UX (Flutter) | `[Matrícula]` |
| **Rios Villegas Christian Gabriel** | Base de Datos, Pruebas & Control de Calidad | `[Matrícula]` |
| **Sergio Alejandro Vironche Alvarez** | Documentación, Requerimientos & Experiencia Interactiva | `[Matrícula]` |

---

## 🎯 Contexto y Objetivo

Los negocios locales de barrio suelen carecer de herramientas digitales accesibles para gestionar su inventario o recibir pedidos a domicilio sin pagar altas comisiones a plataformas externas. **Mercado Local Tepic** resuelve esta necesidad mediante un ecosistema dividido en tres roles operativos:

1. **Comerciante:** Administra su catálogo propio, controla precios y existencias en tiempo real, recibe pedidos filtrados exclusivamente para su tienda y solicita repartidor cuando el paquete está listo.
2. **Cliente:** Explora productos agrupados por comercio local, arma su carrito, registra su dirección de entrega de forma atómica (calle, número exterior, colonia y referencias) y da seguimiento a su pedido en 4 etapas.
3. **Repartidor:** Visualiza los pedidos disponibles en espera de recolección, toma envíos con bloqueo exclusivo para evitar duplicados, entrega en el domicilio y confirma el cobro en efectivo.

---

## 🏗️ Arquitectura y Tecnologías

El sistema opera bajo una arquitectura **Cliente–Servidor en 3 capas** que aísla completamente la base de datos de la aplicación cliente:

* **Frontend:** Flutter (Dart) — Aplicación multiplataforma responsiva (Web / Android / iOS).
* **Backend:** ASP.NET Core 10 Web API (C#) — Lógica de negocio, validación de reglas, control de inventario y seguridad.
* **Base de Datos:** PostgreSQL + Entity Framework Core (LINQ) — Persistencia relacional con migraciones automatizadas.

### Flujo de Estados del Pedido
`1. Pendiente` ➔ `2. Esperando repartidor` ➔ `3. En camino` ➔ `4. Entregado y Pagado`

---

## 🔒 Controles de Seguridad Implementados (ISO/IEC 27001 & OWASP)

* **Cifrado de Contraseñas (PBKDF2):** Uso de `PasswordHasher<Usuario>` con sal criptográfica aleatoria; las credenciales nunca se almacenan en texto plano.
* **Autenticación y Control de Acceso (JWT + RBAC):** Emisión de tokens firmados con **HMAC-SHA256** al iniciar sesión y protección de endpoints mediante atributos `[Authorize(Roles = "...")]`.
* **Prevención de Inyección SQL:** Consultas parametrizadas de forma nativa a través de Entity Framework Core y LINQ.
* **Aislamiento de Base de Datos y Menor Privilegio:** La aplicación Flutter no tiene acceso directo a PostgreSQL; la API se conecta mediante un rol de base de datos con permisos restringidos (`SELECT`, `INSERT`, `UPDATE`, `DELETE`).
* **Validación Dual de Entradas:** Verificación estricta tanto en formularios de Flutter como en los controladores de .NET (stock disponible, precios positivos, dirección atómica y teléfonos exactamente a 10 dígitos).
* **Bitácoras de Auditoría (`ILogger`):** Registro en tiempo real de inicios de sesión exitosos/fallidos, altas de productos y transiciones de estado en los pedidos.

---

## 🚀 Guía Rápida de Ejecución Local

### 1. Requisitos Previos
* [.NET 10 SDK](https://dotnet.microsoft.com/)
* [Flutter SDK](https://flutter.dev/)
* [PostgreSQL 15+](https://www.postgresql.org/)

### 2. Configurar y levantar el Backend
```bash
cd backend/MercadoLocal.API
# Configurar la cadena de conexión y clave JWT en appsettings.json
dotnet restore
dotnet ef database update
dotnet run
