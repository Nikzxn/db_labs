CREATE TABLE goods (
  id           INT PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  name         TEXT NOT NULL CHECK (name <> '') UNIQUE,
  priority     INT  NOT NULL CHECK (priority >= 0)
);

CREATE TABLE warehouse1 (
  id          INT PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  good_id     INT NOT NULL UNIQUE,
  good_count  INT NOT NULL CHECK (good_count >= 0),
  CONSTRAINT fk_warehouse1_goods
    FOREIGN KEY (good_id) REFERENCES goods(id) 
      ON DELETE CASCADE 
      ON UPDATE CASCADE
);

CREATE TABLE warehouse2 (
  id          INT PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  good_id     INT NOT NULL UNIQUE,
  good_count  INT NOT NULL CHECK (good_count >= 0),
  CONSTRAINT fk_warehouse2_goods
    FOREIGN KEY (good_id) REFERENCES goods(id) 
      ON DELETE CASCADE 
      ON UPDATE CASCADE
);

CREATE TABLE sales (
  id           INT PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  good_id      INT NOT NULL,
  good_count   INT NOT NULL CHECK (good_count > 0),
  create_date  DATE NOT NULL DEFAULT CURRENT_DATE,
  CONSTRAINT fk_sales_goods
    FOREIGN KEY (good_id) REFERENCES goods(id) 
      ON DELETE CASCADE 
      ON UPDATE CASCADE
);

