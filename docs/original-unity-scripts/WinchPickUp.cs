using UnityEngine;

public class WinchPickUp : MonoBehaviour
{
	public Transform theDest;

	public bool inRange;

	public bool carried;

	public int ThrowForce = 400;

	private void Start()
	{
		theDest = GameObject.Find("Hook").transform;
	}

	private void Update()
	{
		if (Vector3.Distance(base.gameObject.transform.position, theDest.position) <= 5f)
		{
			inRange = true;
		}
		else
		{
			inRange = false;
		}
		if (Input.GetButtonDown("JoyButton1") && inRange)
		{
			GetComponent<Rigidbody>().useGravity = false;
			GetComponent<Rigidbody>().isKinematic = true;
			base.transform.position = theDest.transform.position;
			base.transform.parent = theDest.transform;
			carried = true;
		}
		if (Input.GetButtonDown("JoyButton2") && carried)
		{
			GetComponent<Rigidbody>().useGravity = true;
			GetComponent<Rigidbody>().isKinematic = false;
			base.transform.parent = null;
			base.transform.position = theDest.transform.position;
			carried = false;
		}
	}
}
