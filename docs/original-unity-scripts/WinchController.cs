using UnityEngine;

public class WinchController : MonoBehaviour
{
	public Transform Hookref;

	public Rigidbody rb;

	public float Torq;

	public Rigidbody Koukku;

	public float Hookrange;

	private bool turning;

	private bool lifting;

	private void Start()
	{
		rb = GetComponent<Rigidbody>();
	}

	private void FixedUpdate()
	{
		float axis = Input.GetAxis("ShipRotorLeft");
		rb.AddTorque(base.transform.forward * Torq * axis);
		float axis2 = Input.GetAxis("ShipRotorRight");
		float num = 0f;
		num = Mathf.Clamp(num -= axis2, -1f, 0f) * Hookrange;
		Koukku.transform.localPosition = new Vector3(0f, 0f, num);
		lifting = true;
	}
}
