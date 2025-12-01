Sub Class_Globals
	Private Root As B4XView
	Private xui As XUI
	Private Home As Button
	Public HP As home
	Private btnadd As Button

	Private ScrollView1 As ScrollView
	Private pnlContainer As B4XView

	Public PlantMon As PlantMonitoring
	Public SelectedPlantID As String
End Sub

Public Sub Initialize As Object
	Return Me
End Sub

Private Sub B4XPage_Created (Root1 As B4XView)
	Root = Root1
	Root.LoadLayout("dashboard")

	HP.Initialize
	B4XPages.AddPage("home", HP)
	PlantMon.Initialize
	B4XPages.AddPage("plantmonitor", PlantMon)

	pnlContainer = ScrollView1.Panel
	pnlContainer.Color = xui.Color_Transparent
End Sub

Public Sub RefreshPlants
    Dim Job As HttpJob
    Job.Initialize("GetDashboard", Me)
    Job.PostString("http://" & Globals.ServerIP & "/SoilMate_php_connection/Getplant_dashboard.php", _
        "user_id=" & Globals.CurrentUser)
	Job.GetRequest.SetContentType("application/x-www-form-urlencoded")

End Sub

Sub JobDone(Job As HttpJob)
	If Job.Success Then
		Select Job.JobName

			Case "GetDashboard"
				Log("Dashboard Raw Response: " & Job.GetString)
				Dim jp As JSONParser
				jp.Initialize(Job.GetString)
				Dim m As Map = jp.NextObject
				If m.Get("success") = True Then
					Dim plants As List = m.Get("plants")
					Starter.DashboardPlants = plants
					BuildUI(plants)
				Else
					Log("Server message: " & m.Get("message"))
				End If

			Case "DeletePlant"
				Log("DeletePlant Response: " & Job.GetString)
				Dim jp As JSONParser
				jp.Initialize(Job.GetString)
				Dim m As Map = jp.NextObject

				If m.Get("success") = True Then
					InsertLog("Plant deleted from dashboard")
					ToastMessageShow("Deleted successfully!", False)

					' 🔄 Refresh only AFTER delete is confirmed
					RefreshPlants
				Else
					ToastMessageShow("Delete failed: " & m.Get("message"), False)
				End If

		End Select

	Else
		Log("Error: " & Job.ErrorMessage)
	End If

	Job.Release
End Sub

Private Sub BuildUI(plants As List)
	If pnlContainer.IsInitialized = False Then
		Log("⚠️ pnlContainer not initialized, skipping UI build")
		Return
	End If

	pnlContainer.RemoveAllViews
	Dim top As Int = 10
	For Each plant As Map In plants
		Dim itemPanel As B4XView = xui.CreatePanel("")
		pnlContainer.AddView(itemPanel, 0, top, ScrollView1.Width, 110dip)

		Dim innerPanel As B4XView = xui.CreatePanel("")
		innerPanel.SetColorAndBorder(0xFFEFEFEF, 2dip, 0xFF3A4E48, 20dip)
		itemPanel.AddView(innerPanel, 5dip, 5dip, itemPanel.Width - 10dip, 100dip)

		' --- Plant Image
		Dim img As ImageView
		img.Initialize("")
		innerPanel.AddView(img, 13dip, 11dip, 80dip, 78dip)
		img.Gravity = Gravity.FILL

		' --- Plant Image (improved, named job and safer handling)
		Dim jImg As HttpJob
		Dim imgFilename As String = plant.GetDefault("images", "")
		If imgFilename = "" Then
			Log("⚠️ No image filename found.")
			Return
		End If

		' First attempt: Added Plants
		Dim urlAdded As String = "http://" & Globals.ServerIP & "/SoilMate_php_connection/Added Plants/" & imgFilename

		' Second attempt: Plants picture
		Dim urlPlants As String = "http://" & Globals.ServerIP & "/SoilMate_php_connection/Plants picture/" & imgFilename

		' Start job
		jImg.Initialize("ImgDownload", Me)
		jImg.Download(urlAdded)

		Wait For (jImg) JobDone(imgJob As HttpJob)

		If imgJob.Success Then
			' Image exists in Added Plants folder
			Log("🌱 Loaded from Added Plants: " & urlAdded)
			img.Bitmap = imgJob.GetBitmap
		Else
			Log("⚠️ Not found in Added Plants, trying Plants picture...")

			' Try second folder
			Dim jImg2 As HttpJob
			jImg2.Initialize("ImgDownload2", Me)
			jImg2.Download(urlPlants)

			Wait For (jImg2) JobDone(imgJob2 As HttpJob)
			If imgJob2.Success Then
				Log("🌱 Loaded from Plants picture: " & urlPlants)
				img.Bitmap = imgJob2.GetBitmap
			Else
				Log("❌ Image not found in BOTH folders: " & imgFilename)
			End If
			jImg2.Release
		End If
		imgJob.Release



		' --- Plant Name
		Dim lblName As Label
		lblName.Initialize("")
		lblName.Text = plant.Get("Name")
		lblName.TextSize = 20
		lblName.Typeface = Typeface.CreateNew(Typeface.SERIF, Typeface.STYLE_BOLD)
		innerPanel.AddView(lblName, 100dip, 20dip, 200dip, 30dip)

		' --- Variety
		Dim lblVariety As Label
		lblVariety.Initialize("")
		lblVariety.Text = "Variety: " & plant.Get("Variety")
		lblVariety.TextSize = 12
		innerPanel.AddView(lblVariety, 100dip, 55dip, 150dip, 20dip)

		' --- Days Elapsed
		Dim lblDays As Label
		lblDays.Initialize("")
		lblDays.Text = plant.GetDefault("days_elapsed", "0") & " days elapsed"
		lblDays.TextSize = 12
		innerPanel.AddView(lblDays, 100dip, 75dip, 150dip, 20dip)

		' --- View button (transparent)
		Dim btnView As Button
		btnView.Initialize("btnView")
		btnView.Color = xui.Color_Transparent
		btnView.Tag = plant
		innerPanel.AddView(btnView, 0, 0, innerPanel.Width, innerPanel.Height)

		' --- Delete button
		Dim btnDel As Button
		btnDel.Initialize("btnDelete")
		btnDel.Text = "Delete"
		btnDel.Tag = plant
		btnDel.TextColor = Colors.Red

		' ----- Rounded background -----
		Dim normal As ColorDrawable
		normal.Initialize(Colors.Gray, 10dip)    ' normal state with radius 10

		Dim pressed As ColorDrawable
		pressed.Initialize(Colors.LightGray, 10dip)   ' pressed state with radius 10

		Dim states As StateListDrawable
		states.Initialize
		states.AddState(states.State_Pressed, pressed)  ' when clicked
		states.AddState(states.State_Enabled, normal)   ' normal default

		btnDel.Background = states

		innerPanel.AddView(btnDel, ScrollView1.Width - 95dip, 25dip, 70dip, 50dip)


		top = top + 110dip
	Next
	pnlContainer.Height = Max(top, ScrollView1.Height)
End Sub

Private Sub btnDelete_Click
	Dim btn As Button = Sender
	Dim plant As Map = btn.Tag
	Dim plantID As Int = plant.GetDefault("id", 0)
	Dim plantName As String = plant.GetDefault("Name", "Plant")

	If plantID = 0 Then
		ToastMessageShow("Invalid plant id", False)
		Return
	End If

	Dim confirm As Object = xui.Msgbox2Async("Delete '" & plantName & "'?", "Confirm", "Yes", "", "No", Null)
	Wait For (confirm) Msgbox_Result (r As Int)
	If r <> xui.DialogResponse_Positive Then Return

	Dim j As HttpJob
	j.Initialize("DeletePlant", Me)
	' Send both id and user_id so the server confirms ownership
	j.PostString("http://" & Globals.ServerIP & "/SoilMate_php_connection/Deleteplant_dashboard.php", "id=" & plantID & "&user_id=" & Globals.CurrentUser)
	j.GetRequest.SetContentType("application/x-www-form-urlencoded")
End Sub

Private Sub InsertLog(msg As String)
	Dim j As HttpJob
	j.Initialize("InsertLog", Me)
	j.PostMultipart("http://" & Globals.ServerIP & "/SoilMate_php_connection/Save_Logs.php", _
        CreateMap("user_id": Globals.CurrentUser, "message": msg), Null)
End Sub

Public Sub ClearDashboard
	If pnlContainer.IsInitialized Then
		pnlContainer.RemoveAllViews
		pnlContainer.Height = 0

	Else
		Log("⚠️ ClearDashboard called but pnlContainer not initialized.")
	End If
End Sub

Private Sub btnView_Click
	Dim btn As B4XView = Sender
	Dim plant As Map = btn.Tag

	' ✅ Safely show the Plant Monitoring page
	If PlantMon.IsInitialized = False Then
		PlantMon.Initialize
		B4XPages.AddPage("plantmonitor", PlantMon)
	End If
	SelectedPlantID = plant.Get("id")
	' ✅ Send data to PlantMonitoring
	B4XPages.ShowPage("plantmonitor")
	PlantMon.LoadPlant(plant)
End Sub


Private Sub btnadd_Click
	B4XPages.ShowPage("home")
End Sub

Private Sub Home_Click
	B4XPages.ShowPage("home")
End Sub