USE iugb_food_ordering;

-- Generated users seed.
-- Replace the value of @PASSWORD_HASH with a bcrypt hash for your chosen password (ex: password123).
-- You can generate it with:
--   node -e "const bcrypt=require('bcryptjs'); bcrypt.hash('password123',10).then(h=>console.log(h))"

SET @PASSWORD_HASH = '$2b$10$JAT6/YN7VhkM1sXm30DXq.DEMe2KlZjYxEf6Pm5G4LfjvjQb3tvUe';

-- Seed users (idempotent by unique email)
-- Updated for new Sequelize schema: using password (not password_hash) and role (not role_id)
INSERT INTO users (userID, name, email, password, role, tickets, createdAt, updatedAt)
VALUES
  ('U-STUDENT-02', 'Test Student', 'student1@iugb.ci', @PASSWORD_HASH, 'student', 10, NOW(), NOW()),
  ('U-STAFF-02', 'Staff 1', 'staff1@iugb.ci', @PASSWORD_HASH, 'staff', 10, NOW(), NOW()),
  ('U-ADMIN-02', 'Admin 1', 'admin1@iugb.ci', @PASSWORD_HASH, 'admin', 10, NOW(), NOW()),
  ('U-DELIV-02', 'Delivery 1', 'delivery1@iugb.ci', @PASSWORD_HASH, 'delivery', 10, NOW(), NOW())
ON DUPLICATE KEY UPDATE
  name = VALUES(name),
  password = VALUES(password),
  role = VALUES(role),
  tickets = VALUES(tickets),
  updatedAt = VALUES(updatedAt);
