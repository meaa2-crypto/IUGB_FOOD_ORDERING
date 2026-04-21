USE iugb_ordering;

INSERT IGNORE INTO roles (id, name) VALUES
  (1, 'student'),
  (2, 'staff'),
  (3, 'admin'),
  (4, 'delivery');

INSERT IGNORE INTO delivery_zones (name) VALUES
  ('Library'),
  ('Residence A'),
  ('Residence B'),
  ('Residence C'),
  ('Administration'),
  ('Amphitheater 1'),
  ('Amphitheater 2'),
  ('Cafeteria'),
  ('Sports Field'),
  ('Main Parking');

INSERT IGNORE INTO time_slots (start_time, end_time, capacity) VALUES
  ('11:00:00', '12:00:00', 50),
  ('12:00:00', '13:00:00', 70),
  ('13:00:00', '14:00:00', 40),
  ('18:00:00', '19:00:00', 60);

INSERT IGNORE INTO categories (name) VALUES
  ('Main Dishes'),
  ('Drinks'),
  ('Snacks');

INSERT IGNORE INTO menu_items (code, name, category_id, price, image_url, stock, is_active) VALUES
  ('PLAT-001', 'Rice with Sauce', 1, 1500.00, 'https://picsum.photos/seed/iugb-riz-sauce/512/512', 30, 1),
  ('PLAT-002', 'Grilled Chicken', 1, 2500.00, 'https://picsum.photos/seed/iugb-poulet-braise/512/512', 20, 1),
  ('BOIS-001', 'Water', 2, 300.00, 'https://picsum.photos/seed/iugb-eau/512/512', 100, 1),
  ('SNK-001', 'Sandwich', 3, 1200.00, 'https://picsum.photos/seed/iugb-sandwich/512/512', 25, 1);

INSERT IGNORE INTO menu_item_options (menu_item_id, name, price_delta, is_active) VALUES
  ((SELECT id FROM menu_items WHERE code = 'SNK-001' LIMIT 1), 'No Onion', 0.00, 1),
  ((SELECT id FROM menu_items WHERE code = 'SNK-001' LIMIT 1), 'Extra Cheese', 200.00, 1),
  ((SELECT id FROM menu_items WHERE code = 'PLAT-002' LIMIT 1), 'Spicy Sauce', 0.00, 1),
  ((SELECT id FROM menu_items WHERE code = 'PLAT-002' LIMIT 1), 'Extra Portion', 500.00, 1);
