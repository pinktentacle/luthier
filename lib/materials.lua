-- luthier: what bars are made of
--
--   E      Young's modulus along the bar (Pa)
--   rho    density (kg/m^3)
--   eta    internal loss factor at 440 Hz; a mode at f decays to -60 dB in
--          about 2.2 / (f * eta) seconds
--   gamma  how the loss grows with frequency: eta(f) = eta * (f/440)^gamma;
--          wood loses its highs faster than metal does
--   h      thickness of a blank (m)
--   sizes  the three lengths of blank on the rack (m)
--   look   how it is drawn
--
-- Values are textbook figures, rounded: rosewood and padauk are the
-- marimba and xylophone woods, kosso the West African one of the balafon,
-- aluminium the vibraphone's, steel the glockenspiel's, bronze the
-- gamelan's, phonolite the stone of lithophones.

return {
  { key = "rosewood", E = 21e9, rho = 1050, eta = 0.0045, gamma = 0.35, h = 0.024,
    sizes = { 0.30, 0.42, 0.55 }, look = "wood", body = 5, grain = 8,
    blurb = "dense and warm, rings long" },
  { key = "padauk", E = 13e9, rho = 750, eta = 0.006, gamma = 0.35, h = 0.024,
    sizes = { 0.30, 0.42, 0.55 }, look = "wood", body = 7, grain = 10,
    blurb = "lighter, brighter, quick to speak" },
  { key = "kosso", E = 12e9, rho = 850, eta = 0.007, gamma = 0.3, h = 0.030,
    sizes = { 0.32, 0.45, 0.60 }, look = "wood", body = 6, grain = 9,
    blurb = "the balafon's wood, thick and dry" },
  { key = "bamboo", E = 18e9, rho = 650, eta = 0.012, gamma = 0.3, h = 0.012,
    sizes = { 0.25, 0.35, 0.48 }, look = "bamboo", body = 9, grain = 12,
    blurb = "light and hollow, a short knock" },
  { key = "aluminium", E = 69e9, rho = 2700, eta = 0.0002, gamma = 0.1, h = 0.012,
    sizes = { 0.30, 0.42, 0.55 }, look = "metal", body = 10, grain = 14,
    blurb = "the vibraphone's: rings for ever" },
  { key = "steel", E = 200e9, rho = 7850, eta = 0.00025, gamma = 0.1, h = 0.008,
    sizes = { 0.12, 0.18, 0.25 }, look = "metal", body = 11, grain = 15,
    blurb = "small and high, a glockenspiel" },
  { key = "bronze", E = 110e9, rho = 8600, eta = 0.0005, gamma = 0.1, h = 0.010,
    sizes = { 0.22, 0.30, 0.40 }, look = "metal", body = 8, grain = 12,
    blurb = "heavy, golden, a gamelan's shimmer" },
  { key = "glass", E = 70e9, rho = 2500, eta = 0.0015, gamma = 0.15, h = 0.010,
    sizes = { 0.20, 0.28, 0.38 }, look = "glass", body = 3, grain = 12,
    blurb = "clear and cold, fragile" },
  { key = "phonolite", E = 40e9, rho = 2500, eta = 0.004, gamma = 0.2, h = 0.030,
    sizes = { 0.35, 0.50, 0.70 }, look = "stone", body = 6, grain = 9,
    blurb = "a sounding stone, ancient" },
}
