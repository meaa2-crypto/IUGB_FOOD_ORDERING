-- Run once if your DB was created before On-Site delivery type existed.
INSERT IGNORE INTO delivery_type (deliveryTypeID, name, description)
VALUES ('DT-ONSITE', 'On-Site', 'Sur place — paiement caisse (QR)');
