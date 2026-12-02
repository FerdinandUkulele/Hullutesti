using UnityEngine;

public class EnterWinch : MonoBehaviour
{
	public bool inRange;

	public bool inControl;

	private WinchController winchScript;

	private GameObject player;

	public Camera winchview;

	private void Start()
	{
		player = GameObject.FindWithTag("Player");
		winchScript = GetComponent<WinchController>();
		winchview.enabled = false;
		winchview.GetComponent<AudioListener>().enabled = false;
	}

	private void Update()
	{
		if (Vector3.Distance(base.transform.position, player.transform.position) <= 3f)
		{
			inRange = true;
		}
		else
		{
			inRange = false;
		}
		if (Input.GetKey(KeyCode.E) && inRange)
		{
			player.transform.parent = base.gameObject.transform;
			winchScript.enabled = true;
			player.SetActive(value: false);
			inControl = true;
			winchview.enabled = true;
			winchview.GetComponent<AudioListener>().enabled = true;
		}
		if (Input.GetKey(KeyCode.Q) && inControl)
		{
			player.transform.parent = null;
			winchScript.enabled = false;
			player.SetActive(value: true);
			inControl = false;
			winchview.enabled = false;
			winchview.GetComponent<AudioListener>().enabled = false;
		}
	}
}
