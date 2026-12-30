-- MLD (PostgreSQL) issu du MCD MERISE. À brancher quand vous ajouterez
-- un backend (API REST) : en v1 l'app stocke les favoris en local.

CREATE TABLE utilisateur (
  id_utilisateur SERIAL PRIMARY KEY,
  nom            VARCHAR(80)  NOT NULL,
  email          VARCHAR(120) NOT NULL UNIQUE,
  mot_de_passe   VARCHAR(255) NOT NULL,
  date_creation  TIMESTAMP    NOT NULL DEFAULT now()
);

CREATE TABLE ville (
  id_ville  SERIAL PRIMARY KEY,
  nom       VARCHAR(100) NOT NULL,
  pays      VARCHAR(60)  NOT NULL,
  latitude  NUMERIC(8,5) NOT NULL,
  longitude NUMERIC(8,5) NOT NULL,
  UNIQUE (nom, latitude, longitude)
);

-- Association UTILISATEUR (0,n) -- FAVORISER -- (0,n) VILLE
CREATE TABLE favori (
  id_utilisateur INT REFERENCES utilisateur ON DELETE CASCADE,
  id_ville       INT REFERENCES ville ON DELETE CASCADE,
  date_ajout     TIMESTAMP NOT NULL DEFAULT now(),
  PRIMARY KEY (id_utilisateur, id_ville)
);

-- Alerte configurée par l'utilisateur pour une ville
CREATE TABLE alerte (
  id_alerte      SERIAL PRIMARY KEY,
  id_utilisateur INT NOT NULL REFERENCES utilisateur ON DELETE CASCADE,
  id_ville       INT NOT NULL REFERENCES ville ON DELETE CASCADE,
  type_alerte    VARCHAR(20) NOT NULL CHECK (type_alerte IN ('pluie','vent','chaleur','cyclone')),
  seuil          NUMERIC(6,2),
  active         BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE historique_consultation (
  id_consultation SERIAL PRIMARY KEY,
  id_utilisateur  INT NOT NULL REFERENCES utilisateur ON DELETE CASCADE,
  id_ville        INT NOT NULL REFERENCES ville ON DELETE CASCADE,
  date_consultation TIMESTAMP NOT NULL DEFAULT now()
);