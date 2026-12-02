using UnityEngine;

public class BoatController : MonoBehaviour
{
	public Rigidbody rb1;

	public Rigidbody rb2;

	public float throttle = 5000f;

	public float steer = 250f;

	public float damper = 125f;

	private void Start()
	{
	}

	private void Update()
	{
		rb1.AddForce(base.transform.forward * (throttle * Input.GetAxis("ShipRotorRight")) * Time.deltaTime * 120f);
		rb2.AddForce(base.transform.forward * (throttle * Input.GetAxis("ShipRotorLeft")) * Time.deltaTime * 120f);
	}
}
