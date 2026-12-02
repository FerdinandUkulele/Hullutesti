using UnityEngine;
using UnityEngine.UI;

public class ScoreManager : MonoBehaviour
{
	public int Money;

	public Text score;

	private void Start()
	{
		Money = 0;
		score.text = "Money " + Money;
	}

	private void Update()
	{
	}
}
