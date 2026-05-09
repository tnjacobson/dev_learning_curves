*Clean Job Applications (NOW)
*NYC DOB publishes datasets on jobs, which appear to be grouped permit information 


global data "${dropbox}/nyc_learning/data/raw"
global output "${dropbox}/nyc_learning/output/data_checks/dob_jobs_now"
cap mkdir "${output}"
set more off
	clear
	
	
*---------------------------------------------------------------------------
*DOB Issuance
*---------------------------------------------------------------------------
import delimited "$data/DOB_NOW__Build_–_Job_Application_Filings_20260507", encoding(ISO-8859-1) clear

keep if jobtype == "New Building"

tab jobtype, sum(existingdwellingunits)


replace existingdwellingunits = 0 if jobtype == "New Building"
gen new_units = proposeddwellingunits - existingdwellingunits

keep if new_units > 0 & !mi(new_units)

gen filingdate_short = substr(filingdate,1,10)
gen date = date(filingdate_short, "MDY")
gen year = year(date)

drop if new_units >= 1000
collapse (rawsum) new_units, by(year)


tw (connect new_units year), ytitle("Units") xtitle("Year")
graph export "${output}/ts_new_units_year_dob_jobs_now.pdf", replace 
