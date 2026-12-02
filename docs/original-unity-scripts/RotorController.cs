using UnityEngine;

public class RotorController : MonoBehaviour
{
	public Rigidbody rbx;

	public Rigidbody rby;

	public float throttle = 500f;

	public float steer = 250f;

	public float damper = 125f;

	private void Start()
	{
	}

	private void Update()
	{
		rbx.AddForce(base.transform.forward * (throttle * Input.GetAxis("Vertical")) * Time.deltaTime);
		rby.AddForce(base.transform.forward * (throttle * Input.GetAxis("Vertical")) * Time.deltaTime);
	}
}
