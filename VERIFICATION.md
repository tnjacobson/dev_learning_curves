# Data Verification Plan: NYC DOB Housing Data

This document describes checks to verify the output of the three cleaning scripts:
`clean_dob_permits.do`, `clean_jobs.do`, and `cluster_firms.do`.

---

## 1. Internal Checks: `dob_permits`

Run after `clean_dob_permits.do` produces `dob_permits.dta`.

### 1.1 Uniqueness
- `isunique bin` — BIN should be unique (one earliest permit per building).
- `isunique bbl` — most BBLs should be unique; flag duplicates for inspection.
- `isunique job` — job number should be unique after the `keep if _n == 1` dedup.

### 1.2 Coverage and missingness
- `count` — log total observations before and after each `keep` or `drop` to build an attrition table.
- `mdesc` — no missing values in `bbl`, `bin`, `borough`, `issuance_date`.
- `tab borough` — all five boroughs present; counts are plausible (Brooklyn and Queens typically largest).

### 1.3 Date range
- `sum issuance_year` — min should be ≥ 1990 (earlier records exist but are sparse); max ≤ current year.
- Spot-check `issuance_year == 1900` or similar sentinel values; these suggest a failed date parse.

### 1.4 BBL format
- All BBLs should be 10 digits: `assert strlen(string(bbl)) == 10`.
- First digit of BBL (borough) should equal `borough`: `gen boro_from_bbl = floor(bbl/1e9)` then `assert boro_from_bbl == borough`.

---

## 2. Internal Checks: `dob_jobs`

Run after `clean_jobs.do` produces `dob_jobs.dta`.

### 2.1 Uniqueness
- `isunique job` — one row per job after the dedup.

### 2.2 Unit plausibility
- `sum new_units` — no negative values after the `proposed - existing` calculation. Negative `new_units` on an A1 job means proposed < existing, which is possible but rare; flag for review.
- `tab jobtype` — confirm only `NB` and `A1` present.
- For NB rows: `assert existingdwellingunits == 0` (this was forced in the code).

### 2.3 Date range
- Same check as §1.3 for `assigned_year`.

### 2.4 BBL format
- Same digit-count and borough-consistency check as §1.4.

---

## 3. Cross-Dataset Consistency: Permits vs. Jobs

After both files exist, merge them and check agreement.

### 3.1 Merge rate
```stata
use dob_permits, clear
merge 1:1 job using dob_jobs, gen(_merge)
tab _merge
```
- A match rate of 80–95% is a reasonable target. Very low rates (~50%) suggest a job-number format difference between files.
- Master-only observations (permits with no matching job) are expected for older records where job applications pre-date the digital dataset.

### 3.2 Unit consistency
For matched NB jobs, `proposeddwellingunits` from jobs should correlate strongly with any unit fields in permits. A scatter plot of the two should cluster near the 45-degree line.

### 3.3 Date ordering
For matched records, the job `assigned_date` should generally precede the permit `issuance_date` (you apply before you get a permit). Flag cases where `issuance_date < assigned_date` by more than 30 days.

---

## 4. External Validation: Census Building Permits Survey (BPS)

The Census Bureau's [Building Permits Survey](https://www.census.gov/construction/bps/) reports new privately-owned residential building permits by geography and year. NYC maps to five counties:

| Borough       | County (FIPS) |
|---------------|---------------|
| Manhattan     | New York, NY (36061) |
| Bronx         | Bronx, NY (36005) |
| Brooklyn      | Kings, NY (36047) |
| Queens        | Queens, NY (36081) |
| Staten Island | Richmond, NY (36085) |

Download annual county-level data from the BPS for the years covered by your DOB data (available as CSV at the Census site).

### 4.1 Annual permit counts
Collapse DOB permits to the year level:
```stata
use dob_permits, clear
keep if issuance_year >= 1990
collapse (count) n_permits = job, by(issuance_year)
```
Compare to the BPS annual total of new residential permits for NYC (sum of the five counties). The series should track closely year-over-year. Expect:
- **Correlation ≥ 0.90** over the full time series.
- A consistent **level offset** is acceptable if the DOB universe is slightly narrower (e.g., the BPS includes 1–4 family units more comprehensively than the NB filter captures).
- Large single-year spikes in one series but not the other warrant investigation (restatements, data lags).

### 4.2 Annual authorized units
Collapse `proposeddwellingunits` from jobs to the year level and compare to BPS "total units authorized":
```stata
use dob_jobs, clear
keep if jobtype == "NB"
collapse (sum) total_units = proposeddwellingunits, by(assigned_year)
```
The BPS reports units in structures of 1, 2, 3–4, and 5+ units. Compare totals. Again expect high correlation; unit counts are more volatile than permit counts due to large multifamily projects.

### 4.3 Borough-level shares
Compute the share of NYC permits in each borough from DOB data and from the BPS county data. Borough shares should be stable over time and consistent across sources. A borough that is 40% of DOB permits but only 20% of BPS permits is a red flag.

---

## 5. Firm Clustering Quality: `cluster_firms.do`

Run after the script produces `dob_permits_firm_ids.dta`.

### 5.1 Coverage
```stata
tab classified
```
The share of permits with `classified == 1` (assigned to a firm) should be high — expect 80%+ if phone numbers are well-populated. A low classified rate suggests the identifier fields are sparse.

### 5.2 Firm-size distribution
```stata
bys firm: gen N = _N
tabstat N, stats(p10 p25 p50 p75 p90 p99 max)
```
The distribution should be right-skewed (many small developers, a few large ones). A median of 1–3 permits per firm is typical for NYC. Firms with thousands of permits are suspicious unless they are well-known large developers.

### 5.3 Known-developer sanity check
Verify that specific developers cluster correctly. The code already tracks Wolkoff (G&M) and Rabsky as a spot-check. For each, confirm:
- All permits that share a phone or name with the seed record are assigned to the same firm ID.
- The total unit count for each firm is plausible given their known portfolio.

### 5.4 Spurious merging (over-clustering)
Check whether the algorithm merges obviously unrelated owners via a shared placeholder value. Run:
```stata
tab ownersbusinessname if !mi(ownersbusinessname), sort
```
If `"llc"`, `"inc"`, or other generic terms still appear as non-empty after cleaning, they could act as bridges and merge unrelated owners into one giant firm. The cleaning step drops these, but confirm they are actually gone in the output.

### 5.5 Isolation of government entities
```stata
tab ownersbusinessname if regexm(ownersbusinessname, "hpd|nyc dep|housing preservation|city of new york")
```
Should return zero rows — all government permits should have been dropped before clustering.

---

## 6. Attrition Log Template

Keep a record of how many observations survive each filter. Fill this in when running the scripts:

| Step | Script | N before | N after | Notes |
|------|--------|----------|---------|-------|
| Raw import | clean_dob_permits | — | | |
| Keep NB job/permit type | clean_dob_permits | | | |
| Keep INITIAL filing status | clean_dob_permits | | | |
| Keep first issuance per BIN | clean_dob_permits | | | |
| Drop missing BBL | clean_dob_permits | | | |
| Keep earliest job per job# | clean_dob_permits | | | |
| Raw import | clean_jobs | — | | |
| Keep NB/A1 job type | clean_jobs | | | |
| Drop missing units | clean_jobs | | | |
| Drop missing BBL | clean_jobs | | | |
| Keep private business type | cluster_firms | | | |
| Drop govt entities | cluster_firms | | | |
| Final permit–firm file | cluster_firms | | | |

A step that drops more than 20% of observations unexpectedly is worth investigating.
