# GivePoint: Donation Center Locator

GivePoint is a role-based Flutter mobile application paired with a Laravel REST API and MySQL database that connects donors in the Philippines with verified charitable donation centers.

- **Donors** locate approved, active donation centers via GPS or manual city/barangay entry, search by name or location, filter by accepted item categories and radius, view center details and live open/closed status, get directions, call the center, and manage saved centers.
- **Charity Organization Representatives** submit new donation centers with proof of legitimacy, check approval status and rejection reasons, receive in-app notifications, update center details, and deactivate centers.
- **Administrators** verify submitted registrations, approve or reject them with a required reason, edit or soft-delete listings, and suspend, reactivate, or delete user accounts.

---

## Project Structure

```text
GivePoint/
├── lib/                    # Flutter mobile frontend (Dart)
│   ├── core/               # API client, token storage, GoRouter, theme, validators, constants
│   ├── models/             # UserModel, CenterModel, ItemCategory, AppNotification
│   ├── services/           # REST API, GPS/geocoding, and device launcher wrappers
│   ├── providers/          # ChangeNotifier state management (Provider)
│   ├── features/           # Auth, Donor, Organization, and Admin screens
│   └── widgets/            # Reusable cards, status badges, confirmation dialogs, error views
├── test/                   # Flutter unit and widget tests
└── backend/                # Laravel REST API + Sanctum auth + MySQL migrations & seeders
    ├── app/
    ├── database/
    └── tests/Feature/      # PHPUnit API & permission enforcement tests
```

---

## Prerequisites

- **Flutter SDK** (`>= 3.47` / Dart `>= 3.13`)
- **PHP** (`>= 8.2`, with `pdo_mysql`, `pdo_sqlite`, `fileinfo`, `mbstring`, `openssl`, `zip`)
- **Composer**
- **MySQL** (`>= 8.0` or MariaDB equivalent)

---

## 1. Backend Setup (Laravel + MySQL)

1. Navigate to the backend folder:
   ```bash
   cd backend
   ```
2. Install PHP dependencies (already installed if cloned with vendor, otherwise run):
   ```bash
   composer install
   ```
3. Configure environment variables:
   - Copy `.env.example` to `.env` if needed (`cp .env.example .env`) and generate an app key:
     ```bash
     php artisan key:generate
     ```
   - Ensure MySQL credentials in `backend/.env` match your local MySQL server:
     ```env
     APP_NAME=GivePoint
     APP_TIMEZONE=Asia/Manila

     DB_CONNECTION=mysql
     DB_HOST=127.0.0.1
     DB_PORT=3306
     DB_DATABASE=givepoint
     DB_USERNAME=root
     DB_PASSWORD=
     ```
4. Create the `givepoint` MySQL database (if not created yet):
   ```sql
   CREATE DATABASE IF NOT EXISTS givepoint CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   ```
5. Run migrations and seeders (creates admin account, sample donor/org accounts, 6 item categories, and sample centers):
   ```bash
   php artisan migrate:fresh --seed
   ```
6. Start the Laravel development server:
   ```bash
   php artisan serve --host=0.0.0.0 --port=8000
   ```

---

## 2. Mobile App Setup (Flutter)

1. From the project root (`GivePoint/`), fetch Dart/Flutter packages:
   ```bash
   flutter pub get
   ```
2. API base URL configuration (`lib/core/constants/api_config.dart`):
   - **Android emulator:** automatically targets `http://10.0.2.2:8000/api`
   - **iOS simulator / Desktop / Web:** automatically targets `http://127.0.0.1:8000/api`
   - **Physical device or custom host:** pass `--dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8000/api`:
     ```bash
     flutter run --dart-define=API_BASE_URL=http://192.168.1.50:8000/api
     ```

---

## Seeded Demo Accounts

| Role | Email | Password | Notes |
|---|---|---|---|
| **Admin** | `admin@givepoint.ph` | `Password123!` | Created only via seeder (never choosable at sign-up) |
| **Donor** | `maria.santos@email.com` | `Password123!` | Pre-seeded with 1 saved center |
| **Charity Organization** | `ana@bayanihan.org` | `Password123!` | Owns approved, pending, rejected, and inactive sample centers |
| **Charity Organization** | `lingap@community.org` | `Password123!` | Owns sample approved and pending centers |
| **Suspended Donor** | `jose.cruz@email.com` | `Password123!` | Used to verify suspended accounts cannot sign in |

---

## REST API Endpoints Summary

- **Auth:** `POST /api/register` (`donor` | `organization`), `POST /api/login`, `POST /api/logout`, `GET /api/me`
- **Shared:** `GET /api/item-categories`, `GET /api/notifications`, `POST /api/notifications/{id}/read`
- **Donor (`role:donor`):** `GET /api/centers`, `GET /api/centers/{id}`, `GET /api/saved-centers`, `POST /api/saved-centers/{center}`, `DELETE /api/saved-centers/{center}`
- **Organization (`role:organization`):** `GET /api/org/centers`, `POST /api/org/centers`, `PUT /api/org/centers/{id}`, `POST /api/org/centers/{id}/deactivate`, `GET /api/org/centers/{id}/proof`
- **Admin (`role:admin`):**
  - `GET /api/admin/overview`
  - `GET /api/admin/registrations`, `GET /api/admin/registrations/{id}`, `GET /api/admin/registrations/{id}/proof`, `POST /api/admin/registrations/{id}/approve`, `POST /api/admin/registrations/{id}/reject`
  - `GET /api/admin/listings`, `PUT /api/admin/listings/{id}`, `DELETE /api/admin/listings/{id}`
  - `GET /api/admin/users`, `POST /api/admin/users/{id}/suspend`, `POST /api/admin/users/{id}/reactivate`, `DELETE /api/admin/users/{id}`

---

## Verification & Tests

Run the backend PHPUnit suite (from `backend/`):
```bash
php artisan test
```

Run Flutter static analysis and widget/unit tests (from project root):
```bash
flutter analyze
flutter test
```
