*Clean Job Applications (NOW)
*NYC DOB publishes datasets on jobs, which appear to be grouped permit information 


global data "${dropbox}/nyc_learning/data/raw"
global output "${dropbox}/nyc_learning/data/derived"
cap mkdir "${output}"
set more off
	clear
	
	
*---------------------------------------------------------------------------
*DOB Issuance
*---------------------------------------------------------------------------
import delimited "$data/DOB_NOW__Build_–_Job_Application_Filings_20260507", encoding(ISO-8859-1) clear
