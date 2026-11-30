-- Cuentas de usuario (correo y contraseña).
create table usuarios (
  id          serial primary key,
  email       text not null unique check (email = lower(email)),
  nombre      text not null,
  hash_clave  text not null,
  creado_en   timestamptz not null default now()
);
