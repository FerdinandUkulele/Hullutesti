using UnityEngine;

public class BouyancySimple : MonoBehaviour
{
	public float randomInterval = 1f;

	public float magnitude = 0.0025f;

	private void Start()
	{
	}

	private void Update()
	{
		Vector3 position = base.transform.position;
		position.y += Mathf.Cos(Time.time * randomInterval) * magnitude;
		base.transform.position = position;
		Vector3 eulerAngles = base.transform.eulerAngles;
		eulerAngles.x = Mathf.Cos(Time.time * randomInterval) * 1.5f;
		base.transform.eulerAngles = eulerAngles;
	}
}
