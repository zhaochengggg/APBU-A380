# Local Windows speech adapted from BIT-ZY/APBU-A380-FlightDeck 000d6f4.
# Only the local Lua toggle authorizes speech. Nothing in the log is code,
# markup, a command argument or a file name.
function Update-CabinSpeech([hashtable]$state,[string]$text){
 $events='(?m)^\[[0-9: .-]+\] \[Lua\] \[A38\] DECK_(VOICE|SAY) ([^\r\n]{1,160})\r?$'
 foreach($eventLine in [regex]::Matches($text,$events)){
  $value=$eventLine.Groups[2].Value
  try{
   if($eventLine.Groups[1].Value -eq 'VOICE'){
    $state.enabled=($value -ceq '1')
    if(!$state.enabled -and $state.voice){$state.voice.SpeakAsyncCancelAll()}
    continue
   }
   if(!$state.enabled -or $state.failed){continue}
   if(!$state.voice){
    Add-Type -AssemblyName System.Speech
    $state.voice=[System.Speech.Synthesis.SpeechSynthesizer]::new()
    $state.voice.Rate=2
    foreach($v in $state.voice.GetInstalledVoices()){
     $lang=$v.VoiceInfo.Culture.TwoLetterISOLanguageName
     if($v.Enabled -and !$state.voices[$lang]){$state.voices[$lang]=$v.VoiceInfo.Name}
    }
   }
   $lang=if($value -match '[\u3400-\u9fff]'){'zh'}else{'en'}
   $state.voice.SpeakAsyncCancelAll()
   if($state.voices[$lang]){$state.voice.SelectVoice($state.voices[$lang])}
   $null=$state.voice.SpeakAsync([string]$value)
  }catch{
   $state.failed=$true
   if($state.voice){$state.voice.Dispose();$state.voice=$null}
   Write-Warning '本机语音不可用。仪表仍可使用。'
  }
 }
}

function Watch-CabinLog($process,[string]$path,[scriptblock]$notify){
 $state=@{enabled=$false;voices=@{}}
 $reader=$null
 $partial=''
 try{
  while(!$process.HasExited){
   $delay=if($state.enabled){250}else{1000}
   if($process.WaitForExit($delay)){break}
   if(!$reader){
    if(!(Test-Path -LiteralPath $path)){continue}
    $stream=[IO.File]::Open($path,'Open','Read','ReadWrite,Delete')
    $reader=[IO.StreamReader]::new($stream,[Text.Encoding]::UTF8)
   }
   $chunk=$partial+$reader.ReadToEnd()
   $end=$chunk.LastIndexOf([char]10)+1
   $partial=$chunk.Substring($end)
   if(!$end){continue}
   $text=$chunk.Substring(0,$end)
   Update-CabinSpeech $state $text
   if($text -match '\[A38\] (?:DECK_(?:RENDER_)?|INSTRUMENTS_|FLIGHT_)ERROR'){
    Write-Warning "仪表异常，请保留日志 $path"
   }
   if($notify){& $notify $text}
  }
 }finally{
  if($reader){$reader.Dispose()}
  if($state.voice){$state.voice.Dispose()}
 }
}
