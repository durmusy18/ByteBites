USE bytebites;

CREATE TABLE businesses (
  business_id      INT            PRIMARY KEY AUTO_INCREMENT,
  owner_id         INT            NOT NULL,
  reviewed_by      INT            NULL,
  name             VARCHAR(120)   NOT NULL,
  business_type    ENUM('restaurant','cafe','bakery','market') NOT NULL,
  description      TEXT           NULL,
  address          VARCHAR(255)   NOT NULL,
  district         VARCHAR(50)    NOT NULL,
  phone            VARCHAR(20)    NOT NULL,
  email            VARCHAR(255)   NULL,
  opening_time     TIME           NOT NULL,
  closing_time     TIME           NOT NULL,
  approval_status  ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  reviewed_at      DATETIME       NULL,
  rejection_reason VARCHAR(255)   NULL,
  created_at       DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       DATETIME       NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (owner_id)    REFERENCES users (user_id) ON DELETE RESTRICT,
  FOREIGN KEY (reviewed_by) REFERENCES users (user_id) ON DELETE RESTRICT,
  INDEX (owner_id),
  INDEX (district, approval_status),
  CHECK (CHAR_LENGTH(REPLACE(name, ' ', '')) >= 2),
  CHECK (CHAR_LENGTH(phone) BETWEEN 10 AND 20),
  CHECK (email IS NULL OR email LIKE '_%@_%._%'),
  CHECK (closing_time > opening_time),
  CHECK ((approval_status = 'pending'  AND reviewed_at IS NULL)
      OR (approval_status <> 'pending' AND reviewed_at IS NOT NULL)),
  CHECK (rejection_reason IS NULL OR approval_status = 'rejected'),
  CHECK ((approval_status = 'pending') = (reviewed_by IS NULL))
) ENGINE=InnoDB;

CREATE TABLE pickup_slots (
  slot_id      INT                PRIMARY KEY AUTO_INCREMENT,
  business_id  INT                NOT NULL,
  start_time   DATETIME           NOT NULL,
  end_time     DATETIME           NOT NULL,
  capacity     SMALLINT UNSIGNED  NOT NULL,
  status       ENUM('open','cancelled') NOT NULL DEFAULT 'open',
  created_at   DATETIME           NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (business_id) REFERENCES businesses (business_id) ON DELETE CASCADE,
  CHECK (end_time > start_time),
  CHECK (DATE(end_time) = DATE(start_time)),
  CHECK (capacity BETWEEN 1 AND 200),
  UNIQUE (business_id, start_time),
  INDEX (status, start_time)
) ENGINE=InnoDB;
