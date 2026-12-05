# UtsavBook — Tent House & Event Rental Management

Multi-tenant SaaS application built with **FastAPI + PostgreSQL/SQLite (Async SQLAlchemy)** and **Flutter (Riverpod + Dio + PDF/WhatsApp + Razorpay)**.

## Project Structure

- `backend/` — FastAPI async REST API, SQLAlchemy 2.0 models, Alembic migrations, double-booking prevention service, subscription check middleware, Razorpay integration, seed script, and pytest suite.
- `mobile/` — Flutter mobile/web/desktop app with English & Hindi toggle, Riverpod state management, TableCalendar, PDF invoice/quotation generation, WhatsApp sharing, and Razorpay checkout.

## Local Development (Pre-Configured)

A `backend/.env` file and seeded SQLite dev database (`backend/tenthouse_dev.db`) are pre-configured for instant local testing.

### Demo Vendor Credentials
- **Phone:** `8840870018`
- **Password:** `password123`
- **Business:** Shree Ganesh Tent House, Jaipur (15-day free trial active, 5 inventory items + 1 sample booking seeded)

### Run Backend API

```bash
cd backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Run migrations, seed, and tests:

```bash
.\.venv\Scripts\python.exe -m alembic upgrade head
.\.venv\Scripts\python.exe -m app.seed
.\.venv\Scripts\python.exe -m pytest -v
```

### Run Production PostgreSQL Stack (Docker)

```bash
cd backend
docker compose up --build -d
```

### Run Flutter App

```bash
cd mobile
flutter pub get
flutter test
flutter run -d chrome
# Or Android emulator:
flutter run
```
