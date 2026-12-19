#include "diner/flyer.dm"
#include "diner/labels.dm"
#include "diner/orders.dm"
#include "diner/packaging.dm"
#include "diner/register.dm"
#include "diner/showcase.dm"
#include "diner/soda.dm"
#include "diner/supply.dm"
#include "diner/tableware.dm"

/// Give a test employee the real job assignment and issued credentials.
/datum/unit_test/proc/allocate_diner_staff(job_type)
	var/datum/job/away_mission/diner/job = SSjob.get_job_type(job_type)
	var/mob/living/carbon/human/consistent/staff = allocate(/mob/living/carbon/human/consistent)
	staff.mind_initialize()
	staff.mind.set_assigned_role(job)
	staff.equipOutfit(job.outfit)
	return staff
