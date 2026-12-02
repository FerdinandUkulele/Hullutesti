using UnityEngine;
using UnityStandardAssets.Characters.FirstPerson;

public class AttachBoat : MonoBehaviour
{
	public GameObject Player;

	private void OnTriggerEnter(Collider other)
	{
		if (other.gameObject == Player)
		{
			Player.transform.parent = base.transform;
		}
	}

	private void OnTriggerStay(Collider other)
	{
		if (other.gameObject == Player)
		{
			Player.transform.parent = base.transform;
			Player.GetComponent<RigidbodyFirstPersonController>().input = base.gameObject.GetComponent<Rigidbody>().velocity;
		}
	}

	private void OnTriggerExit(Collider other)
	{
		if (other.gameObject == Player)
		{
			Player.transform.parent = null;
		}
	}
}
