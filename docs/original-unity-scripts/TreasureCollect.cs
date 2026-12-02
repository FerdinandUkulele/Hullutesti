using UnityEngine;

public class TreasureCollect : MonoBehaviour
{
	private AudioSource Arkkuaudio;

	public AudioSource Spirits;

	public bool TreasureStolen;

	public GameObject theDest;

	public bool inRange;

	public int Gold = 1000;

	private void Start()
	{
		Arkkuaudio = GetComponent<AudioSource>();
		Spirits.enabled = false;
		inRange = false;
		TreasureStolen = false;
	}

	private void Update()
	{
		if (Vector3.Distance(base.gameObject.transform.position, theDest.transform.position) <= 3f)
		{
			inRange = true;
		}
		else
		{
			inRange = false;
		}
	}

	public void OnMouseDown()
	{
		if (inRange && !TreasureStolen)
		{
			Arkkuaudio.Play(0uL);
			Spirits.enabled = true;
			TreasureStolen = true;
		}
	}
}
