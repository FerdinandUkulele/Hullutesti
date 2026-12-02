using UnityEngine;

public class EnterBoat : MonoBehaviour
{
	private bool inVehicle;

	private BoatController vehicleScript;

	private GameObject player;

	public Camera boatview;

	private void Start()
	{
		vehicleScript = GetComponent<BoatController>();
		player = GameObject.FindWithTag("Player");
		boatview.enabled = false;
		boatview.GetComponent<AudioListener>().enabled = false;
	}

	private void OnTriggerStay(Collider other)
	{
		if (other.gameObject.tag == "Player" && !inVehicle && Input.GetKey(KeyCode.E))
		{
			player.transform.parent = base.gameObject.transform;
			vehicleScript.enabled = true;
			player.SetActive(value: false);
			inVehicle = true;
			boatview.GetComponent<AudioListener>().enabled = true;
			boatview.enabled = true;
		}
	}

	private void OnTriggerExit(Collider other)
	{
		_ = other.gameObject.tag == "Player";
	}

	private void Update()
	{
		if (inVehicle && Input.GetKey(KeyCode.Q))
		{
			vehicleScript.enabled = false;
			player.SetActive(value: true);
			player.transform.parent = null;
			inVehicle = false;
			boatview.enabled = false;
			boatview.GetComponent<AudioListener>().enabled = false;
		}
	}
}
