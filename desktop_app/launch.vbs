Option Explicit

Dim fso, shell, appDir, serverJs, psCheck, chromePath, edgePath, url, i

Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

appDir = fso.GetParentFolderName(WScript.ScriptFullName)
serverJs = fso.BuildPath(appDir, "server.mjs")
url = "http://127.0.0.1:51789"

Function IsServerUp()
  On Error Resume Next
  Dim xmlhttp
  Set xmlhttp = CreateObject("MSXML2.XMLHTTP")
  xmlhttp.Open "GET", url & "/__health", False
  xmlhttp.Send
  If Err.Number = 0 And xmlhttp.Status = 200 Then
    IsServerUp = True
  Else
    IsServerUp = False
  End If
  On Error GoTo 0
End Function

Dim nodeExe
nodeExe = "C:\Program Files\nodejs\node.exe"
If Not fso.FileExists(nodeExe) Then
  nodeExe = "node"
End If

If Not IsServerUp() Then
  shell.Run """" & nodeExe & """ """ & serverJs & """", 0, False
  For i = 1 To 25
    WScript.Sleep 200
    If IsServerUp() Then Exit For
  Next
End If

chromePath = "C:\Program Files\Google\Chrome\Application\chrome.exe"
If Not fso.FileExists(chromePath) Then
  chromePath = "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
End If

edgePath = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
If Not fso.FileExists(edgePath) Then
  edgePath = "C:\Program Files\Microsoft\Edge\Application\msedge.exe"
End If

If fso.FileExists(chromePath) Then
  shell.Run """" & chromePath & """ --app=" & url & " --window-size=1220,840", 1, False
ElseIf fso.FileExists(edgePath) Then
  shell.Run """" & edgePath & """ --app=" & url & " --window-size=1220,840", 1, False
Else
  shell.Run url, 1, False
End If
