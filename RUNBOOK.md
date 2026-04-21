# IUGB ORDERING FOOD SERVICES — Runbook

## 1) Prérequis

- Node.js (LTS recommandé)
- MySQL (phpMyAdmin OK)
- Flutter SDK + Android Studio (ou Android SDK) + un émulateur Android

## 2) Démarrage rapide (local)

### Backend

1. Ouvre un terminal dans `backend/`
2. Installe les deps :
   - `npm install`
3. Crée `.env` (copie de `.env.example`) et configure :
   - `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`
   - `JWT_SECRET`
   - `CORS_ORIGINS`
   - `AUTH_RATE_LIMIT_WINDOW_MS`, `AUTH_RATE_LIMIT_MAX`
4. Initialise la base :
   - Exécuter `backend/scripts/schema.sql`
   - Exécuter `backend/scripts/seed.sql`
5. Lance l’API :
   - `npm run dev`

API: `http://localhost:5000`
Healthcheck: `GET /health`

### Flutter (Android Emulator)

1. Ouvre un terminal dans `ordering_food_mobile/`
2. Installe les deps :
   - `flutter pub get`
3. Lance l’app :
   - `flutter run`

Note: sur émulateur Android, l’API doit être accessible via `http://10.0.2.2:5000` (si utilisé dans la config Flutter).

## 3) Comptes seed (exemples)

Les identifiants dépendent du `seed.sql`. Exemples fréquents :

- Admin: `admin1@iugb.ci` / `password123`
- Student: `student1@iugb.ci` / `password123`

## 4) Wallet campus (paiement interne)

### Modèle de données (MySQL)

Tables:

- `wallet_accounts`
  - `user_id` (PK)
  - `balance` (DECIMAL)
- `wallet_transactions`
  - `user_id`
  - `type` (`topup` | `debit`)
  - `amount`
  - `order_id` (nullable)
  - `created_by` (nullable)

### Endpoints (Backend)

#### Côté student (ou tout utilisateur authentifié selon rôle)

- `GET /api/wallet/me`
  - Retour: `{ wallet: { userId, balance, updatedAt } }`

- `GET /api/wallet/me/transactions?limit=50`
  - Retour: `{ transactions: [...] }`

- `GET /api/wallet/me/transactions?limit=50&beforeId=123`
  - Pagination (cursor): retourne les transactions avec `id < beforeId`

#### Côté admin/staff

- `POST /api/wallet/topup`
  - Body: `{ "userId": 1, "amount": 5000 }`

- `GET /api/users/by-email?email=student1@iugb.ci`
  - Retour: `{ user: { id, name, email, role, tickets } }`

### Paiement via wallet

Le paiement se fait avec:

- `POST /api/orders/:id/payments`
  - Body: `{ "method": "wallet", "status": "paid" }`

Règles:

- Débit wallet + décrément stock + création payment sont faits de façon atomique (transaction DB).
- Si solde insuffisant: erreur `400` avec message `Insufficient wallet balance`.
- Si stock insuffisant: erreur `400` avec message `Insufficient stock`.

## 5) Tests (checklist)

### Test Wallet end-to-end

1. Login admin/staff
2. Topup student (`/api/wallet/topup`)
3. Login student
4. Vérifier solde (`/api/wallet/me`)
5. Créer une commande (`POST /api/orders`)
6. Payer la commande avec `method=wallet`
7. Vérifier:
   - solde diminué
   - transaction `debit` créée avec `order_id`

### Pagination transactions (test rapide)

1. Appeler `GET /api/wallet/me/transactions?limit=2`
2. Prendre le plus petit `id` renvoyé (ex: `2`)
3. Appeler `GET /api/wallet/me/transactions?limit=2&beforeId=2`

### Test Stats admin (test rapide)

1. Login admin/staff
2. Appeler `GET /api/admin/stats?days=7`
3. Vérifier que la réponse contient `today` et `lastNDays`

## 6) Migrations DB (wallet hardening)

Si la base existe déjà (et que tu ne veux pas rejouer `schema.sql`), exécute:

```sql
ALTER TABLE wallet_transactions
  MODIFY type ENUM('topup','debit') NOT NULL;

CREATE INDEX idx_wallet_tx_user_id ON wallet_transactions (user_id, id);
CREATE INDEX idx_wallet_tx_order_id ON wallet_transactions (order_id);
```

## 7) UI Flutter (où trouver)

- **Menu**
  - Icône wallet → écran `Wallet campus` (solde + historique)

- **Panier (CartScreen)**
  - Choix méthode de paiement: `mobile_money` ou `wallet`
  - Si wallet sélectionné: affiche solde + désactive paiement si solde insuffisant

- **Admin dashboard**
  - Icône wallet → écran `Topup Wallet`
  - Supporte:
    - recherche par **email** (remplit automatiquement `User ID`)
    - recharge par `User ID` + montant

## 8) Release APK (checklist)

1. Mettre à jour la version
   - `ordering_food_mobile/pubspec.yaml` (`version: x.y.z+build`)
2. Nettoyer et rebuild
   - `flutter clean`
   - `flutter pub get`
3. Build APK release
   - `flutter build apk --release`
4. Récupérer l’APK
   - `ordering_food_mobile/build/app/outputs/flutter-apk/app-release.apk`
5. Vérifier en installant sur un appareil
   - Auth login
   - Création commande
   - Paiement wallet
   - Écran wallet + transactions

## 9) Dépannage

- Backend: vérifier `.env`, accès MySQL, et redémarrer `npm run dev` après ajout d’endpoints.
- Flutter: si changements non visibles:
  - Hot restart (pas seulement hot reload)
  - sinon stop/run
  - sinon `flutter clean` + `flutter pub get` + `flutter run`

## 10) CORS (prod)

Configure `CORS_ORIGINS` dans `backend/.env`.

- Dev: `CORS_ORIGINS=*`
- Prod: `CORS_ORIGINS=https://ton-domaine.com`

Note: Socket.io utilise la même variable `CORS_ORIGINS`.

## 11) Rate limiting (auth)

Les endpoints `POST /api/auth/login` et `POST /api/auth/register` sont limités pour réduire le brute-force.

Variables `.env`:

- `AUTH_RATE_LIMIT_WINDOW_MS` (ex: `60000`)
- `AUTH_RATE_LIMIT_MAX` (ex: `10`)

## 12) Backup DB (script)

Un script PowerShell est fourni (Windows):

- `backend/scripts/backup_db.ps1`

Il utilise les variables d’environnement DB (`DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`) et génère un dump dans:

- `backend/scripts/backups/`
