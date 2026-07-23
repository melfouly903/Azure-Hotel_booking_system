-- WARNING: This schema is for context only and is not meant to be run.
-- Table order and constraints may not be valid for execution.

CREATE TABLE public.rooms (
  room_id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  room_number text NOT NULL,
  room_type text,
  floor bigint,
  price_per_night numeric,
  capacity bigint,
  status text,
  CONSTRAINT rooms_pkey PRIMARY KEY (room_id)
);
CREATE TABLE public.customers (
  customer_id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  name text NOT NULL,
  phone text,
  email text,
  country text,
  notes text,
  vip boolean,
  CONSTRAINT customers_pkey PRIMARY KEY (customer_id)
);
CREATE TABLE public.bookings (
  booking_id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  customer_name text NOT NULL,
  phone text,
  email text,
  room_id bigint,
  check_in date,
  check_out date,
  guests bigint,
  total_price numeric,
  status text,
  created_at timestamp with time zone,
  CONSTRAINT bookings_pkey PRIMARY KEY (booking_id),
  CONSTRAINT bookings_room_id_fkey FOREIGN KEY (room_id) REFERENCES public.rooms(room_id)
);
CREATE TABLE public.documents (
  id bigint NOT NULL DEFAULT nextval('documents_id_seq'::regclass),
  content text,
  metadata jsonb,
  embedding USER-DEFINED,
  CONSTRAINT documents_pkey PRIMARY KEY (id)
);