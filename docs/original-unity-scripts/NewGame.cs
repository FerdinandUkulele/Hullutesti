using UnityEngine;
using UnityEngine.SceneManagement;

public class NewGame : MonoBehaviour
{
	public void OnNewGameClicked()
	{
		SceneManager.LoadScene("LevelConcept");
	}

	public void OnExitClicked()
	{
		Application.Quit();
	}
}
