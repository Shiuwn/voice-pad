package main

import "strings"

// GetUserDefaultUILanguage returns a LANGID. Use the primary language except
// where Chinese locales also identify the preferred script.
func systemLanguage(id uintptr) string {
	switch id & 0x3ff {
	case 4:
		switch id >> 10 {
		case 1, 3, 5, 31:
			return "zh-Hant"
		}
		return "zh"
	case 17:
		return "ja"
	case 18:
		return "ko"
	case 10:
		return "es"
	case 22:
		return "pt"
	case 12:
		return "fr"
	case 7:
		return "de"
	case 25:
		return "ru"
	default:
		return "en"
	}
}

var extraLanguages = [...]string{"ja", "ko", "es", "pt", "fr", "de", "ru"}

// A paired phone can have a different UI language from the desktop.
func messageLanguage(tag, fallback string) string {
	tag = strings.ReplaceAll(strings.ToLower(tag), "_", "-")
	base, rest, _ := strings.Cut(tag, "-")
	switch base {
	case "zh":
		script, _, _ := strings.Cut(rest, "-")
		switch script {
		case "tw", "hk", "mo", "hant":
			return "zh-Hant"
		}
		return "zh"
	case "en":
		return base
	}
	for _, lang := range extraLanguages {
		if lang == base {
			return lang
		}
	}
	return fallback
}

func translate(lang, chinese, english string) string {
	if lang == "zh" || lang == "zh-Hant" {
		return chinese
	}
	for i, code := range extraLanguages {
		if code == lang {
			if text := translations[english][i]; text != "" {
				return text
			}
			break
		}
	}
	return english
}

// Values follow extraLanguages: Japanese, Korean, Spanish, Portuguese, French, German, Russian.
var translations = map[string][7]string{
	"Use ": {
		"使用：",
		"사용: ",
		"Usar ",
		"Usar ",
		"Utiliser ",
		"Verwenden: ",
		"Использовать ",
	},
	"HF-Mirror (third-party mirror)": {
		"HF-Mirror（外部ミラー）",
		"HF-Mirror(외부 미러)",
		"HF-Mirror (terceros)",
		"HF-Mirror (espelho externo)",
		"HF-Mirror (miroir tiers)",
		"HF-Mirror (Drittanbieter)",
		"HF-Mirror (стороннее зеркало)",
	},
	"Download ": {
		"ダウンロード：",
		"다운로드: ",
		"Descargar ",
		"Baixar ",
		"Télécharger ",
		"Herunterladen: ",
		"Скачать ",
	},
	"Remove ": {
		"削除：",
		"삭제: ",
		"Eliminar ",
		"Excluir ",
		"Supprimer ",
		"Entfernen: ",
		"Удалить ",
	},
	"Could not remove the model. Retry when transcription has finished.": {
		"削除できませんでした。文字起こし完了後に再試行してください。",
		"모델을 삭제하지 못했습니다. 받아쓰기가 끝난 후 다시 시도하세요.",
		"No se pudo eliminar el modelo. Inténtalo al finalizar la transcripción.",
		"Não foi possível excluir o modelo. Tente após a transcrição.",
		"Suppression impossible. Réessayez après la transcription.",
		"Modell konnte nicht entfernt werden. Nach der Transkription erneut versuchen.",
		"Не удалось удалить модель. Повторите после расшифровки.",
	},
	"Revoke all phones? You will need to pair them again.": {
		"すべてのスマホの連携を解除しますか？再度ペアリングが必要です。",
		"모든 휴대폰의 연결을 해제할까요? 다시 페어링해야 합니다.",
		"¿Desvincular todos los teléfonos? Tendrás que vincularlos de nuevo.",
		"Desvincular todos os celulares? Será preciso pareá-los novamente.",
		"Dissocier tous les téléphones ? Vous devrez les associer à nouveau.",
		"Alle Kopplungen aufheben? Die Geräte müssen erneut gekoppelt werden.",
		"Отменить все сопряжения? Телефоны придётся подключить заново.",
	},
	"Revocation failed": {
		"解除できませんでした",
		"연결 해제 실패",
		"Error al desvincular",
		"Falha ao desvincular",
		"Échec de la dissociation",
		"Entkoppeln fehlgeschlagen",
		"Не удалось отменить сопряжение",
	},
	"Port busy. Already running?": {
		"ポートが使用中です。すでに起動中か確認してください。",
		"포트가 사용 중입니다. 이미 실행 중인지 확인하세요.",
		"Puerto ocupado. ¿Ya está en ejecución?",
		"Porta em uso. O aplicativo já está aberto?",
		"Port occupé. Application déjà ouverte ?",
		"Port belegt. Läuft die App bereits?",
		"Порт занят. Приложение уже запущено?",
	},
	"Cannot save pairing": {
		"ペアリングを保存できません",
		"페어링 정보를 저장할 수 없습니다",
		"No se pudo guardar el vínculo",
		"Não foi possível salvar o pareamento",
		"Impossible d’enregistrer l’association",
		"Kopplung kann nicht gespeichert werden",
		"Не удалось сохранить сопряжение",
	},
	"Windows receiver": {
		"Windows レシーバー",
		"Windows 수신기",
		"Receptor para Windows",
		"Receptor para Windows",
		"Récepteur Windows",
		"Windows-Empfänger",
		"Приёмник для Windows",
	},
	"Listening": {
		"接続待ち",
		"연결 대기",
		"En espera",
		"Aguardando",
		"En attente",
		"Bereit",
		"Ожидание",
	},
	"Pair your phone": {
		"スマホとペアリング",
		"휴대폰 페어링",
		"Vincula el móvil",
		"Parear celular",
		"Associer le mobile",
		"Handy koppeln",
		"Связать телефон",
	},
	"Join the same Wi-Fi. Open Vibe Key Mobile on your phone and tap Pair computer.": {
		"同じ Wi-Fi に接続し、スマホのアプリからパソコンをペアリングします。",
		"같은 Wi-Fi에 연결하고 휴대폰 앱에서 PC 페어링을 선택하세요.",
		"Usa la misma red Wi-Fi. En la app del móvil, elige vincular el PC.",
		"Use o mesmo Wi-Fi. No app do celular, escolha parear com o PC.",
		"Sur le même Wi-Fi, ouvrez l’appli mobile et choisissez d’associer le PC.",
		"Im selben WLAN in der Handy-App die PC-Kopplung wählen.",
		"Подключитесь к одной сети Wi-Fi. В приложении на телефоне выберите сопряжение с ПК.",
	},
	"Paused": {
		"一時停止中",
		"일시 중지",
		"En pausa",
		"Pausado",
		"En pause",
		"Pausiert",
		"Пауза",
	},
	"Input paused": {
		"入力を一時停止中",
		"입력 일시 중지",
		"Entrada en pausa",
		"Entrada em pausa",
		"Saisie en pause",
		"Eingabe pausiert",
		"Ввод на паузе",
	},
	"Your pairings are saved. Resume input to receive text and shortcuts again.": {
		"ペアリングは保持されます。再開すると文字とショートカットを受信できます。",
		"페어링은 유지됩니다. 입력을 재개하면 텍스트와 단축키를 받습니다.",
		"Se conservan los vínculos. Reanuda la entrada para recibir texto y atajos.",
		"Os vínculos estão salvos. Retome a entrada para receber texto e atalhos.",
		"Associations conservées. Reprenez la saisie pour recevoir texte et raccourcis.",
		"Kopplungen bleiben erhalten. Für Text und Tastenkürzel die Eingabe fortsetzen.",
		"Связи сохранены. Возобновите ввод для приёма текста и команд.",
	},
	"Offline": {
		"オフライン",
		"오프라인",
		"Sin conexión",
		"Sem conexão",
		"Hors ligne",
		"Offline",
		"Нет сети",
	},
	"Join a network": {
		"ネットワーク接続",
		"네트워크 연결",
		"Conectar a una red",
		"Conectar à rede",
		"Accès au réseau",
		"Netz verbinden",
		"Подключить сеть",
	},
	"No private IPv4 address found. Connect to Wi-Fi or Ethernet, then refresh.": {
		"ローカル IPv4 がありません。Wi-Fi または有線で接続し、更新してください。",
		"사설 IPv4가 없습니다. Wi-Fi 또는 유선 연결 후 새로 고치세요.",
		"Sin IPv4 privada. Usa Wi-Fi o Ethernet y actualiza la red.",
		"Sem IPv4 privado. Conecte o Wi-Fi ou cabo e atualize a rede.",
		"Pas d’IPv4 locale. Connectez le Wi-Fi ou Ethernet, puis actualisez.",
		"Keine lokale IPv4. WLAN oder LAN verbinden und aktualisieren.",
		"Нет локального IPv4. Подключите Wi-Fi или кабель и обновите сеть.",
	},
	"Scan to pair": {
		"コードをスキャン",
		"QR 코드 스캔",
		"Escanea el código",
		"Ler código QR",
		"Scanner le code",
		"QR-Code scannen",
		"Сканируйте QR",
	},
	"Scan with the app. Keep this code private. It hides automatically after 60 seconds.": {
		"アプリでスキャンしてください。コードは共有しないでください。60 秒後に消えます。",
		"앱으로 스캔하세요. 코드를 공유하지 마세요. 60초 후 숨겨집니다.",
		"Escanea con la app. No compartas el código. Se ocultará en 60 s.",
		"Leia pelo app. Não compartilhe o código. Ele some em 60 s.",
		"Scannez avec l’appli. Ne partagez pas le code. Il disparaît après 60 s.",
		"Mit der App scannen. Code nicht teilen. Er verschwindet nach 60 s.",
		"Сканируйте в приложении. Никому не показывайте код. Он исчезнет через 60 с.",
	},
	"Connected": {
		"接続済み",
		"연결됨",
		"Conectado",
		"Conectado",
		"Connecté",
		"Verbunden",
		"Подключено",
	},
	"Ready to dictate": {
		"音声入力できます",
		"받아쓰기 준비됨",
		"Listo para dictar",
		"Pronto para ditar",
		"Prêt à dicter",
		"Diktat bereit",
		"Можно диктовать",
	},
	"Focus a text field on this PC. Hold to talk on your phone, then review the text before sending.": {
		"PC の入力欄を選び、スマホのボタンを長押しして話します。送信前に内容を確認します。",
		"PC 입력란을 클릭하고 휴대폰 버튼을 길게 눌러 말하세요. 보내기 전에 확인하세요.",
		"Haz clic en un campo del PC. Mantén pulsado para hablar y revisa antes de enviar.",
		"Clique no campo do PC. Segure o botão no celular e fale. Revise antes de enviar.",
		"Cliquez dans un champ du PC. Maintenez le bouton pour dicter. Relisez avant l’envoi.",
		"Ins PC-Textfeld klicken. Taste am Handy zum Sprechen halten. Text vor dem Senden prüfen.",
		"Выберите поле на ПК. Говорите, удерживая кнопку на телефоне. Проверьте текст до отправки.",
	},
	"Not available": {
		"利用不可",
		"사용 불가",
		"No disponible",
		"Indisponível",
		"Indisponible",
		"Nicht verfügbar",
		"Недоступно",
	},
	"Local IPv4 address": {
		"ローカル IPv4 アドレス",
		"로컬 IPv4 주소",
		"Dirección IPv4 local",
		"Endereço IPv4 local",
		"Adresse IPv4 locale",
		"Lokale IPv4-Adresse",
		"Локальный IPv4-адрес",
	},
	"Close to keep running in the tray. Right-click the tray icon to quit.": {
		"閉じてもトレイで動作します。終了はアイコンを右クリック。",
		"창을 닫아도 실행됩니다. 종료하려면 트레이 아이콘을 우클릭하세요.",
		"Al cerrar sigue en la bandeja. Clic derecho en el icono para salir.",
		"Ao fechar, continua na bandeja. Clique com o botão direito para sair.",
		"La fenêtre se réduit dans la zone de notification. Clic droit pour quitter.",
		"Schließen minimiert in den Infobereich. Rechtsklick zum Beenden.",
		"При закрытии окно сворачивается в трей. Правый клик для выхода.",
	},
	"Tray unavailable. Keep this window open.": {
		"トレイが使えません。ウィンドウは開いたままにしてください。",
		"트레이를 쓸 수 없습니다. 창을 열어 두세요.",
		"Bandeja no disponible. Mantén la ventana abierta.",
		"Bandeja indisponível. Mantenha esta janela aberta.",
		"Zone de notification indisponible. Gardez la fenêtre ouverte.",
		"Infobereich nicht verfügbar. Fenster offen lassen.",
		"Трей недоступен. Оставьте окно открытым.",
	},
	"Choose a model · 148 MB or 574 MB": {
		"モデル選択 · 148 MB / 574 MB",
		"모델 선택 · 148 MB / 574 MB",
		"Elige modelo · 148 MB o 574 MB",
		"Modelo · 148 MB ou 574 MB",
		"Modèle · 148 Mo ou 574 Mo",
		"Modell · 148 MB oder 574 MB",
		"Модель · 148 МБ или 574 МБ",
	},
	"Verifying model…": {
		"モデルを検証中…",
		"모델 확인 중…",
		"Verificando modelo…",
		"Verificando modelo…",
		"Vérification du modèle…",
		"Modell wird geprüft…",
		"Проверка модели…",
	},
	"Downloading ": {
		"ダウンロード中 ",
		"다운로드 중 ",
		"Descargando ",
		"Baixando ",
		"Téléchargement ",
		"Download ",
		"Загрузка ",
	},
	"Ready · Select Whisper on your phone": {
		"準備完了 · スマホで Whisper を選択",
		"준비됨 · 휴대폰에서 Whisper 선택",
		"Listo · Elige Whisper en el móvil",
		"Pronto · Escolha Whisper no celular",
		"Prêt · Choisissez Whisper sur le mobile",
		"Bereit · Am Handy Whisper wählen",
		"Готово · Выберите Whisper на телефоне",
	},
	"Transcribing on this PC…": {
		"この PC で文字起こし中…",
		"이 PC에서 받아쓰기 중…",
		"Transcribiendo en este PC…",
		"Transcrevendo neste PC…",
		"Transcription sur ce PC…",
		"Lokale Transkription…",
		"Расшифровка на ПК…",
	},
	"Check the network and disk space.": {
		"通信環境と空き容量を確認してください",
		"네트워크와 저장 공간을 확인하세요",
		"Revisa la red y el espacio en disco",
		"Verifique a rede e o espaço em disco",
		"Vérifiez le réseau et l’espace disque",
		"Netzwerk und Speicherplatz prüfen",
		"Проверьте сеть и место на диске",
	},
	"Hide code": {
		"コードを隠す",
		"코드 숨기기",
		"Ocultar código",
		"Ocultar código",
		"Masquer le code",
		"Code ausblenden",
		"Скрыть код",
	},
	"Pair another phone": {
		"別のスマホを追加",
		"다른 휴대폰 페어링",
		"Vincular otro móvil",
		"Parear outro celular",
		"Associer un autre mobile",
		"Weiteres Handy koppeln",
		"Добавить телефон",
	},
	"Show QR code": {
		"QR コードを表示",
		"QR 코드 표시",
		"Mostrar código QR",
		"Mostrar código QR",
		"Afficher le code QR",
		"QR-Code anzeigen",
		"Показать QR-код",
	},
	"Resume input": {
		"入力を再開",
		"입력 재개",
		"Reanudar entrada",
		"Retomar entrada",
		"Reprendre la saisie",
		"Eingabe fortsetzen",
		"Возобновить ввод",
	},
	"Pause input": {
		"入力を一時停止",
		"입력 일시 중지",
		"Pausar entrada",
		"Pausar entrada",
		"Suspendre la saisie",
		"Eingabe pausieren",
		"Приостановить ввод",
	},
	"Revoke all pairings": {
		"すべての連携を解除",
		"모든 페어링 해제",
		"Desvincular todos",
		"Desvincular todos",
		"Tout dissocier",
		"Alle entkoppeln",
		"Отменить все сопряжения",
	},
	"Cancel download": {
		"ダウンロードを中止",
		"다운로드 취소",
		"Cancelar descarga",
		"Cancelar download",
		"Annuler le téléchargement",
		"Download abbrechen",
		"Отменить загрузку",
	},
	"Verifying…": {
		"検証中…",
		"확인 중…",
		"Verificando…",
		"Verificando…",
		"Vérification…",
		"Prüfung…",
		"Проверка…",
	},
	"Transcribing…": {
		"文字起こし中…",
		"받아쓰기 중…",
		"Transcribiendo…",
		"Transcrevendo…",
		"Transcription…",
		"Transkription…",
		"Расшифровка…",
	},
	"Manage models…": {
		"モデル管理…",
		"모델 관리…",
		"Gestionar modelos…",
		"Gerenciar modelos…",
		"Gérer les modèles…",
		"Modelle verwalten…",
		"Управление моделями…",
	},
	"Retry or switch…": {
		"再試行または変更…",
		"재시도 또는 변경…",
		"Reintentar o cambiar…",
		"Tentar ou trocar…",
		"Réessayer ou changer…",
		"Erneut oder wechseln…",
		"Повторить или сменить…",
	},
	"Choose model…": {
		"モデル選択…",
		"모델 선택…",
		"Elegir modelo…",
		"Escolher modelo…",
		"Choisir le modèle…",
		"Modell wählen…",
		"Выбрать модель…",
	},
	"Refresh network": {
		"ネットワーク更新",
		"네트워크 새로 고침",
		"Actualizar red",
		"Atualizar rede",
		"Actualiser le réseau",
		"Netz aktualisieren",
		"Обновить сеть",
	},
	"Switch network": {
		"ネットワーク切替",
		"네트워크 변경",
		"Cambiar red",
		"Trocar rede",
		"Changer de réseau",
		"Netz wechseln",
		"Сменить сеть",
	},
	"Waiting for network": {
		"ネットワーク待ち",
		"네트워크 대기",
		"Esperando red",
		"Aguardando rede",
		"En attente du réseau",
		"Warte auf Netzwerk",
		"Ожидание сети",
	},
	"&Open Vibe Key Mobile": {
		"Vibe Key Mobile を開く(&O)",
		"Vibe Key Mobile 열기(&O)",
		"&Abrir Vibe Key Mobile",
		"&Abrir Vibe Key Mobile",
		"&Ouvrir Vibe Key Mobile",
		"Vibe Key Mobile ö&ffnen",
		"&Открыть Vibe Key Mobile",
	},
	"&Resume input": {
		"入力を再開(&R)",
		"입력 재개(&R)",
		"&Reanudar entrada",
		"&Retomar entrada",
		"&Reprendre la saisie",
		"Eingabe fort&setzen",
		"&Возобновить ввод",
	},
	"&Pause input": {
		"入力を一時停止(&P)",
		"입력 일시 중지(&P)",
		"&Pausar entrada",
		"&Pausar entrada",
		"&Suspendre la saisie",
		"Eingabe &pausieren",
		"&Приостановить ввод",
	},
	"Re&voke all pairings…": {
		"すべての連携を解除(&V)…",
		"모든 페어링 해제(&V)…",
		"&Desvincular todos…",
		"&Desvincular todos…",
		"Tout &dissocier…",
		"Alle &entkoppeln…",
		"Отменить все &сопряжения…",
	},
	"E&xit Vibe Key Mobile": {
		"Vibe Key Mobile を終了(&X)",
		"Vibe Key Mobile 종료(&X)",
		"&Salir de Vibe Key Mobile",
		"&Sair do Vibe Key Mobile",
		"&Quitter Vibe Key Mobile",
		"Vibe Key Mobile &beenden",
		"Вы&ход из Vibe Key Mobile",
	},
	"The tray icon is unavailable. Quit and stop receiving input?": {
		"トレイを使用できません。終了して受信を停止しますか？",
		"트레이를 쓸 수 없습니다. 앱을 종료하고 수신을 중지할까요?",
		"Bandeja no disponible. ¿Salir y dejar de recibir datos?",
		"Bandeja indisponível. Sair e parar de receber dados?",
		"Zone de notification indisponible. Quitter et arrêter la réception ?",
		"Infobereich nicht verfügbar. Beenden und Empfang stoppen?",
		"Трей недоступен. Выйти и прекратить приём?",
	},
	"Paused or revoked": {
		"一時停止中または連携解除済み",
		"입력이 중지되었거나 페어링이 해제되었습니다",
		"Entrada pausada o vínculo eliminado",
		"Entrada pausada ou vínculo removido",
		"Saisie suspendue ou association supprimée",
		"Pausiert oder entkoppelt",
		"Приём на паузе или сопряжение отменено",
	},
	"Focus a regular input field": {
		"通常の入力欄を選択してください",
		"일반 입력란을 선택하세요",
		"Selecciona un campo de texto normal",
		"Selecione um campo de texto comum",
		"Sélectionnez un champ de texte standard",
		"Normales Textfeld auswählen",
		"Выберите обычное поле ввода",
	},
	"Invalid recording length or format": {
		"録音の長さか形式が無効です",
		"녹음 길이 또는 형식이 잘못되었습니다",
		"Duración o formato de grabación no válido",
		"Duração ou formato de gravação inválido",
		"Durée ou format audio invalide",
		"Ungültige Aufnahmelänge oder ungültiges Format",
		"Неверная длина или формат записи",
	},
	"No speech detected": {
		"音声が検出されませんでした",
		"음성이 감지되지 않았습니다",
		"No se detectó voz",
		"Nenhuma voz detectada",
		"Aucune voix détectée",
		"Keine Sprache erkannt",
		"Речь не обнаружена",
	},
	"Already transcribing another recording": {
		"別の録音を文字起こし中です",
		"다른 녹음을 처리 중입니다",
		"Ya se está transcribiendo otra grabación",
		"Outra gravação está sendo transcrita",
		"Une autre transcription est en cours",
		"Andere Aufnahme wird bereits transkribiert",
		"Уже идёт расшифровка другой записи",
	},
	"Choose and download a Whisper model on Windows first": {
		"先に Windows で Whisper モデルを選んでダウンロードしてください",
		"먼저 Windows에서 Whisper 모델을 선택하고 다운로드하세요",
		"Primero elige y descarga un modelo Whisper en Windows",
		"Primeiro escolha e baixe um modelo Whisper no Windows",
		"Choisissez et téléchargez un modèle Whisper sous Windows",
		"Zuerst unter Windows ein Whisper-Modell auswählen und herunterladen",
		"Сначала выберите и скачайте модель Whisper в Windows",
	},
	"Transcription interrupted or timed out. Try a shorter recording.": {
		"文字起こしが中断またはタイムアウトしました。短い録音で再試行してください",
		"받아쓰기가 중단되었거나 시간이 초과되었습니다. 짧게 녹음해 보세요",
		"Transcripción interrumpida o agotada. Prueba una grabación más corta.",
		"Transcrição interrompida ou tempo esgotado. Tente uma gravação mais curta.",
		"Transcription interrompue ou délai dépassé. Essayez un extrait plus court.",
		"Transkription unterbrochen oder Zeitlimit erreicht. Kürzere Aufnahme versuchen.",
		"Расшифровка прервана или время истекло. Попробуйте более короткую запись.",
	},
	"Transcription failed. Check the model or use phone dictation.": {
		"文字起こし失敗。モデルを確認するかスマホで音声入力してください",
		"받아쓰기 실패. 모델을 확인하거나 휴대폰 받아쓰기를 사용하세요",
		"Falló la transcripción. Revisa el modelo o usa el dictado del móvil.",
		"Falha na transcrição. Verifique o modelo ou use o ditado no celular.",
		"Échec de transcription. Vérifiez le modèle ou utilisez la dictée du téléphone.",
		"Transkription fehlgeschlagen. Modell prüfen oder am Handy diktieren.",
		"Ошибка расшифровки. Проверьте модель или диктуйте на телефоне.",
	},
	"No valid transcript": {
		"有効なテキストがありません",
		"인식된 텍스트가 없습니다",
		"Sin transcripción válida",
		"Nenhuma transcrição válida",
		"Aucune transcription valide",
		"Kein gültiger Text erkannt",
		"Текст не распознан",
	},
	"App changed": {
		"アプリが変わりました",
		"앱이 변경되었습니다",
		"Cambió la aplicación",
		"O aplicativo mudou",
		"L’application a changé",
		"App gewechselt",
		"Приложение изменилось",
	},
	"Shortcut failed": {
		"ショートカットが失敗しました",
		"단축키 실행 실패",
		"Falló el atajo",
		"Falha no atalho",
		"Échec du raccourci",
		"Tastenkürzel fehlgeschlagen",
		"Не удалось применить сочетание клавиш",
	},
	"Focus changed. Insert manually.": {
		"入力先が変わりました。手動で挿入してください",
		"입력 위치가 바뀌었습니다. 직접 삽입하세요",
		"Cambió el foco. Inserta el texto manualmente.",
		"O foco mudou. Insira o texto manualmente.",
		"Le champ a changé. Insérez le texte manuellement.",
		"Fokus geändert. Text manuell einfügen.",
		"Фокус изменился. Вставьте текст вручную.",
	},
	"Check focus and permissions": {
		"入力先と権限を確認してください",
		"입력 위치와 권한을 확인하세요",
		"Revisa el foco y los permisos",
		"Verifique o foco e as permissões",
		"Vérifiez le champ actif et les autorisations",
		"Fokus und Berechtigungen prüfen",
		"Проверьте поле ввода и разрешения",
	},
	"Use phone dictation and manual send": {
		"スマホで音声入力し、手動で送信してください",
		"휴대폰에서 받아쓴 후 직접 전송하세요",
		"Dicta en el móvil y envía manualmente",
		"Dite no celular e envie manualmente",
		"Dictez sur le téléphone et envoyez manuellement",
		"Am Handy diktieren und manuell senden",
		"Диктуйте на телефоне и отправьте вручную",
	},
	"Remove Whisper %s?\nOther models and pairings will be kept.": {
		"Whisper %s を削除しますか？他のモデルと連携は保持されます。",
		"Whisper %s 모델을 삭제할까요? 다른 모델과 페어링은 유지됩니다.",
		"¿Eliminar Whisper %s? Se conservan los demás modelos y vínculos.",
		"Excluir Whisper %s? Os outros modelos e vínculos serão mantidos.",
		"Supprimer Whisper %s ? Les autres modèles et associations seront conservés.",
		"Whisper %s entfernen? Andere Modelle und Kopplungen bleiben erhalten.",
		"Удалить Whisper %s? Другие модели и сопряжения сохранятся.",
	},

	"HF-Mirror (third party, direct)":      {"HF-Mirror（外部・直接接続）", "HF-Mirror(외부 미러, 직접 연결)", "HF-Mirror (terceros, directo)", "HF-Mirror (terceiros, direto)", "HF-Mirror (tiers, accès direct)", "HF-Mirror (Drittanbieter, direkt)", "HF-Mirror (стороннее, напрямую)"},
	"Import model…":                        {"モデルを読み込む…", "모델 가져오기…", "Importar modelo…", "Importar modelo…", "Importer un modèle…", "Modell importieren…", "Импорт модели…"},
	"Connection failed. Try HF-Mirror.":    {"接続失敗。HF-Mirror をお試しください", "연결 실패. HF-Mirror를 이용하세요", "Sin conexión. Prueba HF-Mirror.", "Falha de conexão. Tente HF-Mirror.", "Connexion impossible. Essayez HF-Mirror.", "Keine Verbindung. HF-Mirror versuchen.", "Нет связи. Попробуйте HF-Mirror."},
	"Verification failed. Switch sources.": {"検証失敗。ダウンロード元を変更してください", "검증 실패. 다운로드 출처를 변경하세요", "Verificación fallida. Cambia de fuente.", "Falha na verificação. Troque a fonte.", "Échec du contrôle. Changez de source.", "Prüfung fehlgeschlagen. Quelle wechseln.", "Ошибка проверки. Смените источник."},
	"Load failed. Check available memory.": {"読み込み失敗。空きメモリを確認してください", "로드 실패. 여유 메모리를 확인하세요", "Error de carga. Revisa la memoria RAM.", "Erro ao carregar. Confira a memória RAM.", "Échec du chargement. Vérifiez la RAM.", "Ladefehler. Freien RAM prüfen.", "Сбой загрузки. Проверьте память."},
	"Check disk space and permissions.":    {"空き容量と権限を確認してください", "저장 공간과 권한을 확인하세요", "Revisa el espacio y los permisos.", "Confira o espaço e as permissões.", "Vérifiez l’espace disque et les droits.", "Speicherplatz und Rechte prüfen.", "Проверьте место на диске и права."},
}
