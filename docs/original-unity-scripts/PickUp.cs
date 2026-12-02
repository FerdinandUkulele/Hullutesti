using UnityEngine;

public class PickUp : MonoBehaviour
{
	public Transform theDest;

	public bool inRange;

	public bool carried;

	public int ThrowForce = 400;

	private void Start()
	{
		theDest = GameObject.Find("Destination").transform;
		GetComponent<Rigidbody>().useGravity = true;
	}

	private void Update()
	{
		if (Vector3.Distance(base.gameObject.transform.position, theDest.position) <= 3f)
		{
			inRange = true;
		}
		else
		{
			inRange = false;
		}
		if (Input.GetButtonDown("Fire2") && carried)
		{
			GetComponent<Rigidbody>().useGravity = true;
			GetComponent<Rigidbody>().isKinematic = false;
			base.transform.parent = null;
			carried = false;
			GetComponent<Rigidbody>().AddForce(theDest.forward * ThrowForce);
		}
	}

	public void OnMouseDown()
	{
		if (inRange)
		{
			GetComponent<Rigidbody>().useGravity = false;
			GetComponent<Rigidbody>().isKinematic = true;
			base.transform.position = theDest.transform.position;
			base.transform.parent = theDest.transform;
			carried = true;
		}
	}

	public void OnMouseUp()
	{
		if (carried)
		{
			GetComponent<Rigidbody>().useGravity = true;
			GetComponent<Rigidbody>().isKinematic = false;
			base.transform.parent = null;
			base.transform.position = theDest.transform.position;
			carried = false;
		}
	}
}
