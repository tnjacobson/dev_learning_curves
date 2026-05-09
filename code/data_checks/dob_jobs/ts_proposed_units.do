
global data "${dropbox}/nyc_learning/data/derived"
global output "${dropbox}/nyc_learning/output/data_checks/dob_jobs"

*Benchmarking Permits in NYC 


global census  "${dropbox}/development/data/derived/census_permits_survey"

use "${census}/bps_survey", clear
gen nyc = . 
replace nyc = 1 if state == 36 & inlist(county, 5,47,61,81,85)
keep if nyc == 1 
collapse (rawsum) units, by(nyc year)

tw (connect units year)

rename units census_units

tempfile census 
save `census'


use "${data}/dob_jobs", clear 

collapse (rawsum) proposeddwelling new_units, by(assigned_year)

tw (connect new_units  assigned_year) (connect proposeddwelling  assigned_year) , ytitle("Units") xtitle("Filing Year") ///
	legend(order(1 "New Units" 2 "Proposed Units") ring(0) col(1) pos(11) size(medium))
graph export "${output}/ts_new_units_year_dob_jobs.pdf", replace

rename assigned_year year 

merge 1:1 year using `census', keep(3)

tw (connect new_units  year) (connect proposeddwelling  year) (connect census_units  year)  , ytitle("Units") xtitle("Filing Year") ///
	legend(order(1 "New Units" 2 "Proposed Units" 3 "Census") ring(0) col(1) pos(11) size(medium))
graph export "${output}/ts_new_units_year_dob_jobs_census.pdf", replace 


*Old APproach

use "${derived}/nyc/dob_permits", clear
merge m:1 job using "${derived}/nyc/dob_jobs",  keepusing(proposeddwellingunits) keep(3)

collapse (rawsum) proposeddwellingunits, by(issuance_year)

rename issuance_year year 

merge 1:1 year using `census', keep(3)

tw (connect proposeddwellingunits year) ///
(connect census_units year), ///
ytitle("Permitted Units") ///
xtitle("Year") ///
legend(order(1 "NYC Data" 2 "Census Survey") col(1) ring(0) pos(11) size(medium))

graph export "${output}/ts_new_units_year_dob_permits_jobs_census.pdf", replace 
