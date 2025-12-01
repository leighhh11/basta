' yellowcorn.bas - Plant detail + Add to dashboard
Sub Class_Globals
	Private Root As B4XView
	Private xui As XUI
	Private backbtn As ImageView
	Public HP As home

	Private imgplant As ImageView
	Private lblname As Label
	Private lblscientificname As Label
	Private lblorigin As Label
	Private lblarea As Label
	Private lblvariety As Label
	Private Panel As Panel
	Private lblSpecification As Label
	Private lbltype As Label

	Private CurrentPlantImage As String
	Private btnadd As Button
	Private PendingPlant As Map
	Private CurrentPlantId As Int

	Private ImageView1 As ImageView
	Private ScrollView1 As ScrollView
	Private Panelscroll As Panel
End Sub

Public Sub Initialize As Object
	Return Me
End Sub

Private Sub B4XPage_Created (Root1 As B4XView)
	Root = Root1
	Root.LoadLayout("yellowcorn")

	HP.Initialize
	B4XPages.AddPage("home", HP)

	If PendingPlant.IsInitialized Then
		ApplyData(PendingPlant)
		PendingPlant = Null
	End If
	SetupScroll
End Sub

Private Sub SetupScroll
	If Panelscroll.IsInitialized Then Panelscroll.RemoveView
	ScrollView1.Panel.AddView(Panelscroll, 0, 0, ScrollView1.Width, Panelscroll.Height)
	ScrollView1.Panel.Height = Panelscroll.Height
End Sub

Private Sub backbtn_Click
	B4XPages.ShowPage("home")
End Sub

Private Sub btnAdd_Click
	If lblname.Text.Trim = "" Or lblvariety.Text.Trim = "" Then
		xui.MsgboxAsync("Please provide at least Name and Variety.", "Validation")
		Return
	End If

	If Globals.CurrentUser = 0 Then
		xui.MsgboxAsync("No logged-in user id. Please login.", "Error")
		Return
	End If

	Dim Job As HttpJob
	Job.Initialize("AddPlant", Me)

	Dim params As Map
	params.Initialize
	params.Put("user_id", Globals.CurrentUser)
	params.Put("plant_id", CurrentPlantId)
	params.Put("Name", lblname.Text)
	params.Put("Variety", lblvariety.Text)
	params.Put("images", CurrentPlantImage)

	' -------------------------------------------------------------------
	' 🔥 RESET DAY TIMER TO ZERO FOR THIS NEWLY ADDED PLANT
	' -------------------------------------------------------------------
	Dim DatePlanted As Long = DateTime.Now      ' resets day 0 = today
	Dim DaysToHarvest As Int = 90               ' Use your default value

	Dim DateToHarvest As Long = DatePlanted + (DaysToHarvest * DateTime.TicksPerDay)

	params.Put("date_planted", DateTime.Date(DatePlanted))
	params.Put("date_to_harvest", DateTime.Date(DateToHarvest))
	params.Put("days_to_harvest", DaysToHarvest)

	' OPTIONAL (only if your PHP table supports it)
	params.Put("days_elapsed", 0)   ' ⬅️ forces the day counter to reset

	' -------------------------------------------------------------------

	Job.PostMultipart("http://" & Globals.ServerIP & "/SoilMate_php_connection/Addedplant_to_dashboard.php", params, Null)
	Wait For (Job) JobDone(Job As HttpJob)

	If Job.Success Then
		Dim raw As String = Job.GetString
		Log("AddPlant Raw: " & raw)
		If raw.StartsWith("{") Then
			Dim p As JSONParser
			p.Initialize(raw)
			Dim resp As Map = p.NextObject

			If resp.ContainsKey("success") And resp.Get("success") = True Then
				Dim newId As Int = resp.GetDefault("id", 0)

				Log("Monitoring data saved for plant ID: " & newId)

				' Insert log for plant add
				InsertLog("You added " & lblname.Text & " to dashboard")

				xui.MsgboxAsync(lblname.Text & " added successfully!", "Success")

				Try
					B4XPages.GetPage("dashboard").As(dashboard).RefreshPlants
				Catch
				End Try

				B4XPages.ShowPage("dashboard")

			Else
				xui.MsgboxAsync("Server error: " & resp.GetDefault("message", "Unknown server response"), "Error")
			End If
		Else
			xui.MsgboxAsync("Invalid server response: " & raw, "Error")
		End If
	Else
		xui.MsgboxAsync("Network error: " & Job.ErrorMessage, "Error")
	End If

	Job.Release
End Sub

' Save log to DB
Private Sub InsertLog(msg As String)
	Dim j As HttpJob
	j.Initialize("InsertLog", Me)
	j.PostMultipart("http://" & Globals.ServerIP & "/SoilMate_php_connection/Save_Logs.php", _
        CreateMap("user_id": Globals.CurrentUser, "message": msg), Null)
End Sub

Public Sub LoadData(plant As Object)
	If plant Is Map Then
		If Root.IsInitialized = False Then
			PendingPlant = plant
		Else
			ApplyData(plant)
		End If
	Else
		Log("LoadData called with wrong type: " & plant)
	End If
End Sub

Private Sub ApplyData(plant As Map)
	CurrentPlantId = plant.GetDefault("id", 0)
	lblname.Text = plant.GetDefault("Name", "N/A")
	lblscientificname.Text = plant.GetDefault("Scientific_Name", "N/A")
	lbltype.Text = plant.GetDefault("Type", "N/A")
	lblorigin.Text = plant.GetDefault("Origin", "N/A")
	lblarea.Text = plant.GetDefault("Area", "N/A")
	lblvariety.Text = plant.GetDefault("Variety", "N/A")
	lblSpecification.Text = plant.GetDefault("Specification", "N/A")

	CurrentPlantImage = plant.GetDefault("images", "")
	If CurrentPlantImage <> "" Then
		Dim imgJob As HttpJob
		imgJob.Initialize("imgJob", Me)
		imgJob.Download("http://" & Globals.ServerIP & "/SoilMate_php_connection/Plants picture/" & CurrentPlantImage)
	End If
End Sub

Sub JobDone(Job As HttpJob)
	If Job.Success Then
		If Job.JobName = "imgJob" Then
			Dim bmp As Bitmap = Job.GetBitmap
			imgplant.Bitmap = bmp
		End If
	Else
		Log("HTTP Error in yellowcorn: " & Job.ErrorMessage)
	End If
	Job.Release
End Sub