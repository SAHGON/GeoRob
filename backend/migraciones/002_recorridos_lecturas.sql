-- Un recorrido es una pasada del carro; el uuid lo genera la app.
create table recorridos (
  uuid        uuid primary key,
  usuario_id  integer not null references usuarios (id) on delete cascade,
  nombre      text,
  inicio      timestamptz not null,
  creado_en   timestamptz not null default now()
);
create index recorridos_usuario_idx on recorridos (usuario_id, inicio desc);

-- Lecturas del DHT11 con la posición estimada (cm). id_local es el id del firmware.
create table lecturas (
  id              bigserial primary key,
  recorrido_uuid  uuid not null references recorridos (uuid) on delete cascade,
  id_local        integer not null check (id_local > 0),
  ts_carro        bigint not null,
  fecha           timestamptz not null,
  x               real not null,
  y               real not null,
  humedad         real check (humedad between 0 and 100),
  temp            real,
  unique (recorrido_uuid, id_local)
);
