package webmail

import std.collection.ArrayList
import std.io.InputStream
import std.env.getVariable
import std.convert.*
import stdx.net.http.{ServerBuilder, HttpContext}
import stdx.encoding.url.Form
import mail4cj.mail.MailFactoryImpl
import mail4cj.mail.api.{Session, Folder}
import mail4cj.util.Properties

func escape(s: String): String {
    s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")
}

func readBody(input: InputStream): String {
    let buffer = Array<Byte>(4096, repeat: 0)
    let all = ArrayList<Byte>()
    while (true) {
        let n = input.read(buffer)
        if (n <= 0) {
            break
        }
        for (i in 0..n) {
            all.add(buffer[i])
        }
        if (all.size > 16384) {
            throw Exception("Request too large")
        }
    }
    String.fromUtf8(all.toArray())
}

func page(content: String): String {
    "<!doctype html><meta charset='utf-8'><meta name='viewport' content='width=device-width'>" +
        "<title>Webmail</title><body style='font-family:sans-serif;max-width:640px;margin:auto;padding:16px'>" +
        content
}

let loginForm = "<h1>Webmail</h1><form method='post' action='/inbox'>" +
    "<p>Access code <input name='code' type='password' required>" +
    "<p>IMAP host <input name='host' value='imap.gmail.com' required>" +
    "<p>Email <input name='email' type='email' required>" +
    "<p>App password <input name='password' type='password' required>" +
    "<p><button>Show inbox</button></form>"

func inboxHtml(host: String, email: String, password: String): String {
    let props = Properties([
        ("mail.store.protocol", "imap"),
        ("mail.imap.ssl.enable", "true")
    ])
    let session = Session.getInstance(MailFactoryImpl(props))
    let store = session.getStore("imap") ?? throw Exception("No IMAP store")
    store.connect(host, 993, email, password)
    try {
        let inbox = store.getFolder("INBOX")
        inbox.open(Folder.READ_ONLY)
        let messages = inbox.getMessages()
        var html = "<h1>${escape(email)}</h1><ul>"
        var i = messages.size - 1
        var shown = 0
        while (i >= 0 && shown < 20) {
            let subject = messages[i].getSubject() ?? "(no subject)"
            html += "<li>${escape(subject)}</li>"
            i--
            shown++
        }
        inbox.close(false)
        return html + "</ul><a href='/'>Back</a>"
    } finally {
        store.close()
    }
}

func allowedHost(host: String): Bool {
    let list = getVariable("ALLOWED_IMAP_HOSTS") ?? "imap.gmail.com"
    for (item in list.split(",")) {
        if (item == host) {
            return true
        }
    }
    false
}

func send(ctx: HttpContext, content: String): Unit {
    ctx.responseBuilder.header("Content-Type", "text/html; charset=utf-8").body(page(content))
}

main(): Int64 {
    // Public on Cloud Run, so refuse to start without an access code.
    let accessCode = getVariable("APP_ACCESS_CODE") ?? ""
    if (accessCode.size < 16) {
        println("Set APP_ACCESS_CODE to at least 16 characters")
        return 1
    }
    let port = UInt16.parse(getVariable("PORT") ?? "8080")
    let server = ServerBuilder().addr("0.0.0.0").port(port).build()

    server.distributor.register("/", {ctx => send(ctx, loginForm)})
    server.distributor.register("/inbox", {ctx =>
        try {
            let form = Form(readBody(ctx.request.body))
            let host = form.get("host") ?? ""
            let email = form.get("email") ?? ""
            let password = form.get("password") ?? ""
            if ((form.get("code") ?? "") != accessCode || !allowedHost(host)) {
                send(ctx, "<p>Wrong access code, or mail server not allowed.</p><a href='/'>Back</a>")
            } else {
                send(ctx, inboxHtml(host, email, password))
            }
        } catch (e: Exception) {
            println("Inbox error: ${e.message}")
            send(ctx, "<p>Could not open the inbox. Check the server log.</p><a href='/'>Back</a>")
        }
    })

    println("Listening on port ${port}")
    server.serve()
    return 0
}
