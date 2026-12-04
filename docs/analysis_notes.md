# Analysis notes

Results of `sql/04_analysis.sql` on the full 2025 dataset (6,879,484 completed flights). Each result is followed by a one-line interpretation. Costs use the default rate of $98.41 per delay minute (see `docs/assumptions.md`).

## A1. Headline KPIs

| Flights | Delayed | On-time % | Avg arrival delay | Delay minutes | Avg minutes per delayed flight |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 6,879,484 | 1,534,638 | 77.7% | 8.5 min | 118,781,929 | 77.4 |

**Interpretation:** about 1 in 5 flights (22.3%) arrives 15 or more minutes late, and a delayed flight runs well over an hour late on average. At the default rate, that is an estimated **$11.69B** in direct operating cost.

## Q1. Routes

**Q1a. Top routes by total delay minutes (at least 1,000 flights)**

| Rank | Route | Flights | % delayed | Delay minutes |
| ---: | --- | ---: | ---: | ---: |
| 1 | LGA-ORD (New York → Chicago) | 11,206 | 30.2 | 310,309 |
| 2 | ORD-LGA | 11,176 | 29.8 | 296,573 |
| 3 | ATL-MCO | 8,022 | 31.9 | 200,105 |
| 4 | MCO-EWR | 6,416 | 30.0 | 196,040 |
| 5 | DCA-BOS | 8,829 | 27.1 | 193,296 |
| 6 | ATL-EWR | 5,910 | 35.1 | 185,547 |
| 7 | ORD-EWR | 5,838 | 33.8 | 183,071 |

**Interpretation:** the highest-impact routes are dense shuttle and hub-to-hub routes in the Northeast corridor and through Chicago, Atlanta and Orlando. Both directions of LGA–ORD lead the ranking.

**Q1b. Top routes by delay rate**

The most unreliable routes (DCA-HPN 39.5%, DFW-MSN 37.9%, ASE-DFW 37.4%, HPN-DCA 37.1%) are low-volume regional routes, mostly out of DCA and DFW.

**Interpretation:** reliability and impact are different problems. The least reliable routes carry few flights, so fixing them barely moves total delay minutes.

**Q1c. Routes in both top-20 lists:** only **ATL-EWR** (impact rank 6, reliability rank 20).

**Interpretation:** ATL-EWR is the one route that is both high-volume and chronically late, which makes it the clearest single-route target.

**Q1d. Concentration:** the top 1% of qualifying routes (23 routes) carry 3.6% of all delay minutes, and the top 10% carry 22.1%.

**Interpretation:** delay is spread across the network rather than concentrated on a few routes. Route-by-route fixes have limited reach, so airport-level and schedule-level levers matter more.

## Q2. Causes, timing, carriers and airports

**Q2a. Share of attributed delay minutes by cause**

| Cause | Minutes | Share | Est. cost |
| --- | ---: | ---: | ---: |
| Late aircraft | 43,862,971 | 39.2% | $4.32B |
| Carrier | 36,326,377 | 32.5% | $3.57B |
| NAS | 24,483,761 | 21.9% | $2.41B |
| Weather | 7,108,714 | 6.4% | $0.70B |
| Security | 152,802 | 0.1% | $0.02B |

**Interpretation:** 71.6% of delay minutes come from causes the airlines control, either directly (carrier) or as knock-on from an earlier delayed flight (late aircraft). Weather is a small share of delay minutes.

**Q2b. Cause mix by carrier**

- Late-aircraft share is highest at Southwest (51.3%), PSA (50.4%), Frontier (50.3%) and American (45.7%).
- Carrier-caused share is highest at Hawaiian (61.7%), SkyWest (47.6%) and Delta (42.8%).
- NAS share is highest at Spirit (46.4%), Republic (34.4%) and United (32.7%).

**Interpretation:** carriers face different problems. Some lose most of their minutes to propagation across tight aircraft rotations, others to their own operations, others to airspace and airport congestion, so one fix will not fit all.

**Q2c. Cause mix on the top-10 routes**

Routes into Newark carry very high NAS shares: MCO-EWR 54.2%, ATL-EWR 52.7%, ORD-EWR 47.6%. LGA–ORD and DCA–BOS split more evenly between NAS and late aircraft.

**Interpretation:** at Newark, congestion in the airspace and at the airport (NAS) is the main driver, and airlines can't fix it with their own scheduling. Across the network, flights touching New York-area airports carry a 36.1% NAS share against 19.8% elsewhere.

**Q2d. Month**

- **Worst months:** July (28.9% delayed), June (28.3%) and December (26.8%).
- **Best month:** September (16.6%).
- June, July and December carry 34.3% of delay minutes on 25.9% of flights.

**Interpretation:** delay is seasonal. Summer thunderstorms and peak volumes, plus the December holidays, account for a disproportionate share of delay minutes.

**Q2e. Day of week:** Sunday is worst (26.4% delayed), followed by Monday (23.8%). Tuesday is best (18.4%).

**Interpretation:** the weekend-return peak (Sunday and Monday) is the most fragile part of the week.

**Q2f. Scheduled departure hour**

| Departure hour | % delayed | Late-aircraft share |
| --- | ---: | ---: |
| 05:00 | 8.9% | 13.3% |
| 08:00 | 14.5% | 22.9% |
| 12:00 | 21.1% | 39.6% |
| 17:00 | 31.2% | 43.0% |
| 19:00 | 32.6% (peak) | 49.7% |

Flights departing from 15:00 onwards are 39.9% of flights but carry 54.6% of delay minutes (64.9M minutes, an estimated $6.39B).

**Interpretation:** delays build up through the day as late aircraft push delays onto later flights. Early-morning flights are the most reliable.

**Q2g. Carrier on-time ranking**

- **Best:** Hawaiian 82.7%, Delta 80.2%, SkyWest 79.3%.
- **Worst:** Frontier 72.1%, PSA 72.5%, JetBlue 73.8%, American 74.3%.
- American is the largest single source of delay minutes: 21.35M minutes, an estimated $2.10B.

**Interpretation:** American combines low on-time performance with high volume, so it carries the most total cost. Frontier and PSA are the least reliable.

**Q2h. Cancellations by reason**

| Reason | Share of cancellations |
| --- | ---: |
| Weather | 61.6% |
| Carrier | 20.5% |
| NAS | 17.8% |
| Security | ~0% |

102,876 cancellations in total.

**Interpretation:** weather causes only 6.4% of delay minutes but most cancellations. When weather is severe, airlines cancel flights rather than delay them.

**Q2i. Cancellation rate by carrier:** highest at PSA (4.58%), Republic (3.26%) and Envoy (2.24%); lowest at Allegiant (0.47%).

**Interpretation:** the regional carriers that fly for the major airlines cancel most often. This is consistent with majors cancelling regional flights first during disruption.

**Q2j. Origin airports by delay minutes**

| Airport | Share of delay minutes | % delayed |
| --- | ---: | ---: |
| ORD | 5.7% | 26.5% |
| DFW | 5.7% | 28.7% |
| DEN | 4.9% | 25.7% |
| ATL | 4.5% | 24.0% |

Together these four hubs carry 20.7% of delay minutes (an estimated $2.43B) on 18.2% of flights.

**Interpretation:** the large connecting hubs are where delay is generated and then spread, and DFW has the highest delay rate of the four.
