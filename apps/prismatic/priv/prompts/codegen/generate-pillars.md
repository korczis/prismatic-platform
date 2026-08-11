For strategical one pager from [INDUSTRY] generate strategical [PILLARS_COUNT] pillars each having [INITIATIVES_PER_PILLAR] in [FORMAT] format

it should follow this structure:

```
strategic_pillars:
  - name: Innovation and Technology
    description: "Lead the market through cutting-edge technology and innovation in vehicle design, production, and customer experience."
    focus_areas:
      - Electrification: "Prioritize the development of Electric Vehicles (EVs) and hybrid solutions."
      - Autonomous Driving: "Invest in AI and sensor technologies for self-driving vehicles."
      - Connected Vehicles: "Enhance IoT integration for smarter, connected cars (e.g., V2V and V2X communication)."
      - Sustainability: "Develop eco-friendly materials, lightweight designs, and green manufacturing processes."
    initiatives:
      - name: Launch EV-First Product Line
        description: "Develop and release an all-electric vehicle line targeting mass and luxury markets."
      - name: Establish Smart Car Ecosystem
        description: "Create a seamless connected car ecosystem integrating advanced telematics and over-the-air updates."
      - name: Invest in Next-Gen Battery Tech
        description: "Collaborate with suppliers to reduce battery costs and improve energy density."
```

INDUSTRY: automotive
PILLARS_COUNT: 5
INITIATIVES_PER_PILLAR: 2 to 4
FORMAT: pretty printed json