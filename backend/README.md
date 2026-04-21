# IUGB ORDERING FOOD SERVICES – Backend

## Prérequis

- Node.js (LTS recommandé)
- MySQL (phpMyAdmin en local OK)

## Configuration

1. Crée un fichier `.env` (copie de `.env.example`).
2. Vérifie que MySQL tourne et que les accès correspondent.

## Base de données

Exécute dans phpMyAdmin (ou client MySQL):

1. `scripts/schema.sql`
2. `scripts/seed.sql`

## Lancer l’API

Dans `backend/`:

- `npm install`
- `npm run dev`

API: `http://localhost:5000`
Healthcheck: `GET /health`

## Socket.io

- Connexion avec `auth: { token: "<JWT>" }`
- Rooms: `user:{userId}`, `role:{role}`, `order:{orderId}` via event `join.order`

## Endpoints MVP

- Auth: `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/auth/me`
- Menu: `GET /api/categories`, `GET /api/menu-items`, `GET /api/delivery-zones`
- Orders: `POST /api/orders`, `GET /api/orders/my`, `GET /api/orders/:id`
- Payments: `POST /api/orders/:id/payments`
- Admin: `GET /api/users`, `PATCH /api/users/:id/role`, `PATCH /api/users/:id/tickets`
