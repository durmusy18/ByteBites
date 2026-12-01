USE ByteBites;
CREATE TABLE users (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(100) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(20) NULL,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('customer','owner','admin') NOT NULL DEFAULT 'customer',
  district VARCHAR(50) NULL,
  status ENUM('active','suspended','deleted') NOT NULL DEFAULT 'active',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_login_at DATETIME NULL,
  INDEX (role, status)
);
CREATE TABLE categories (
  category_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(50) NOT NULL UNIQUE,
  description VARCHAR(255) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO categories (name, description) VALUES
 ('Bakery','Bread and pastries'), ('Meals','Cooked meals'), ('Desserts','Cakes and sweets');

INSERT INTO users (full_name, email, phone, password_hash, role, district) VALUES
 ('Hussein Tama','tamatest@bytebites.com','05001112233','pAssWord12','admin','Kadıköy'),
 ('Mehmet Selim Ozutok','ozutoktest@bytebites.com','05002223344','pAssWord21','customer','Beşiktaş');
