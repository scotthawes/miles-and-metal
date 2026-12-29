# GPS filtering and running distance — resources

## Knowledge

- [Reference: "Calculate distance, bearing and more between Latitude/Longitude points" — Chris Veness](https://www.movable-type.co.uk/scripts/latlong.html)
  The haversine derivation, the spherical-earth error budget (up to ~0.3%),
  and the handy constants — 0.0001° of latitude is about 11.1 m. Use for: the
  distance formula itself and any question about whether spherical maths is
  good enough.
- [Study: "Accuracy of Distance Recordings in Eight Positioning-Enabled Sport Watches" — Gilgen-Ammann, Schweizer & Wyss, JMIR mHealth uHealth 2020;8(6):e17118](https://pubmed.ncbi.nlm.nih.gov/32396865/)
  Instrument validation of real watches on real courses. Use for: what accuracy
  is actually achievable, and for calibrating expectations when a watch and a
  phone disagree.

## Wisdom (Communities)

Not yet chosen. The natural places are the GymMane issue tracker (#326 is the
GPS request) and a running-data community; both are pending the user's
preference, which is not yet known.

## Gaps

- No high-trust source yet on jitter gates or gap handling specifically; the
  lesson derives those from first principles instead of citing a blog post.
- No source on Android's fused location provider behaviour, which ticket 02
  will need once the service is wired to a device.
