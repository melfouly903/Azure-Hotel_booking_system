# 🏨 Hotel AI Booking Bot (n8n + Telegram + Gemini + Supabase)

An AI-powered hotel assistant that lives in Telegram. Guests can ask questions
about the hotel (rooms, amenities, policies) and book a room directly in the
chat — the AI agent checks live availability, calculates the price, creates
the booking, and emails a confirmation, all without a human in the loop.

Built entirely as a set of **n8n workflows**.

## ✨ Features

- 💬 **Telegram front-end** — guests chat with the bot like a normal contact.
- 🤖 **AI Agent (Google Gemini)** with conversation memory per chat, so it
  remembers context across messages.
- 📚 **RAG knowledge base** — hotel FAQs (amenities, breakfast, check-in
  policy, etc.) are stored as embeddings in Supabase (pgvector) and retrieved
  on demand, so the bot never invents answers.
- 📅 **Live availability check** — cross-references room capacity/type
  against existing confirmed bookings for date overlaps.
- 🧾 **Automated booking creation** — writes the booking, marks the room as
  occupied, and calculates the total price.
- 📧 **Email confirmation** — sends a formatted confirmation email via Gmail
  once a booking is created.
- 🌍 **Bilingual** — the agent replies in whichever language the guest uses
  (Arabic or English, per the system prompt).

## 🏗️ Architecture

```mermaid
flowchart TD
    A[Guest message on Telegram] --> B[Telegram Trigger]
    B --> C[AI Agent - Gemini]
    C <--> M[Simple Memory<br/>per chat_id]
    C <--> K[Supabase Vector Store<br/>hotel knowledge base]
    C -- "1. check availability" --> D[Sub-workflow:<br/>Check Availability]
    D --> E[(Supabase: rooms)]
    D --> F[(Supabase: bookings)]
    C -- "2. create booking" --> G[Sub-workflow:<br/>Create Booking]
    G --> F
    G --> E
    G --> H[Gmail: send confirmation]
    C --> I[Format & send reply]
    I --> B
```

The main bot workflow calls the other two workflows **as tools**, so the LLM
decides when to check availability and when to create a booking — it never
calls `Create Booking` before `Check Availability` returns `available: true`.

## 📁 Repository structure

```
.
├── workflows/
│   ├── hotel-telegram-bot.json     # Main workflow: Telegram + AI Agent + RAG
│   ├── check-availability.json     # Sub-workflow: availability lookup
│   └── create-booking.json         # Sub-workflow: create booking + email
├── sql/
│   └── schema.sql                  # Supabase tables + match_documents() fn
└── README.md
```

## ⚙️ How it works

### 1. `hotel-telegram-bot.json` — the main workflow
- **Telegram Trigger** receives the incoming message.
- **AI Agent** (Gemini `gemini-3.1-flash-lite`) runs with a system prompt
  that defines the assistant's persona and the full booking workflow logic.
- **Simple Memory** keeps a rolling window of the conversation, keyed by the
  Telegram `chat.id`.
- **Supabase Vector Store** is exposed to the agent as a RAG tool for
  answering general hotel questions.
- Two more tools are exposed to the agent, each calling a sub-workflow:
  - `Call 'Check availability'`
  - `Call 'Create Booking'`
- The agent's reply is cleaned up (markdown asterisks stripped) and sent
  back to the guest via **Send a text message**.

### 2. `check-availability.json`
Given `room_type`, `guests`, `check_in`, `check_out`:
1. Fetches rooms matching type/capacity that are marked `Available`.
2. Fetches all `Confirmed` bookings.
3. In a Code node, filters out any room whose existing bookings overlap the
   requested date range.
4. Returns the list of truly available rooms (or `available: false`).

### 3. `create-booking.json`
Given the guest's details and a `room_id` (from the availability check):
1. Looks up the room to get its nightly price.
2. Calculates `total_price` from the number of nights.
3. Inserts a row into `bookings` (`status = Confirmed`).
4. Updates the room's `status` to `Occupied`.
5. Sends a confirmation email via Gmail.
6. Returns a JSON summary to the AI Agent.

## 🧰 Prerequisites

- A running [n8n](https://n8n.io) instance (self-hosted or cloud) with the
  **LangChain nodes** package enabled (`@n8n/n8n-nodes-langchain`).
- A [Telegram bot](https://core.telegram.org/bots#how-do-i-create-a-bot) token
  (via [@BotFather](https://t.me/BotFather)).
- A [Supabase](https://supabase.com) project with the `pgvector` extension
  enabled.
- A Google AI Studio / Gemini API key (for chat + embeddings).
- A Gmail account connected via OAuth2 (for confirmation emails).

## 🚀 Setup

1. **Create the database.**
   Run [`sql/schema.sql`](sql/schema.sql) in your Supabase project's SQL
   editor. This creates `rooms`, `bookings`, `documents`, and the
   `match_documents` similarity-search function.

2. **Populate the knowledge base.**
   Load your hotel's FAQ / policy content into the `documents` table with
   Gemini embeddings (e.g. with an n8n "Insert into Vector Store" workflow,
   or any script using the Gemini embeddings API).

3. **Add credentials in n8n:**
   | Credential | Used by |
   |---|---|
   | Telegram API | `hotel-telegram-bot.json` |
   | Google Gemini (PaLM) API | `hotel-telegram-bot.json` |
   | Supabase API | all three workflows |
   | Gmail OAuth2 | `create-booking.json` |

4. **Import the workflows** into n8n in this order (so the tool-workflow
   references resolve): `check-availability.json` →
   `create-booking.json` → `hotel-telegram-bot.json`.

5. **Re-map credentials.** n8n workflow exports carry the *original*
   instance's credential IDs. After import, open each Supabase / Gmail /
   Telegram / Gemini node and re-select your own credential — n8n won't do
   this automatically.

6. **Re-link the tool sub-workflows.** In `hotel-telegram-bot.json`, the
   `Call 'Check availability'` and `Call 'Create Booking'` tool nodes
   reference the sub-workflows by their original workflow ID. After
   importing, open each tool node and re-select the corresponding
   workflow from the dropdown.

7. **Activate all three workflows** and message your Telegram bot.

## ⚠️ Notes & known gaps

- `total_price` is calculated in `create-booking.json` and included in the
  confirmation email, but is not currently written to the `bookings` table.
  The schema here includes an optional `total_price` column if you'd like to
  persist it — just add a `total_price` field to the **Create a row** node.
- Availability logic assumes a room is either free or held by one active
  booking at a time (no multi-room combining or overbooking protection at
  the DB level — consider adding a unique constraint or a transaction if you
  expect concurrent bookings).
- The system prompt is bilingual (Arabic/English) — adjust it if you need
  other languages or a different hotel name/persona.


