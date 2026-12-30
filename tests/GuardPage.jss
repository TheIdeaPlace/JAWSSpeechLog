; For control.ps1 -Part guard, in a test VM only. Puts up a page whose buttons call the speech log the way a broken
; or old page would. It expects 401 logs, so a selection takes three parts, with the last two logs selected.
include "hjConst.jsh"
include "hjGlobal.jsh"
include "common.jsm"

globals
	int SpeechLog_PageNumber

script GuardPage()
var string number
number = IntToString(SpeechLog_PageNumber)
UserBufferClearResultsViewer()
UpdateResultsViewerTitle("JAWS Speech Log Control")
UserBufferAddTextResultsViewer("Open", "SpeechLogControlOpen(\"\")", "Open")
UserBufferAddTextResultsViewer("<p>Test page</p><button onclick='sw()'>pause again</button><button onclick='call([0,2],N,2)'>middle missing</button>"
	+ "<button onclick='call([1,2],N,2)'>first missing</button><button onclick='call([0,1,2],N-1,2)'>old page</button>"
	+ "<button onclick='call([0,1,2],N,3)'>wrong count</button><button onclick='call([0,1,2],N,2)'>good</button>"
	+ "<script>var s=document.querySelector('a').getAttribute('href').split('SpeechLogControlOpen')[0],q=String.fromCharCode(34),N=" + number + ";"
	+ "var no=function(c){return Array(c+1).join('n')};var parts=[no(180),no(180),no(39)+'yy'];"
	+ "function call(list,num,picked){list.forEach(function(i,k){setTimeout(function(){location.href=s+'SpeechLogControlDelete('+q+parts[i]+q+','+i+',3,'+picked+','+num+')'},k*300)})}"
	+ "function sw(){location.href=s+'SpeechLogControlSwitch('+q+'pause'+q+')'}</script>")
endScript
