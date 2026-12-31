//! The runner in a host's own process: the tests, component contracts and budgets of a page.

use loom_compiler::{
    Prelude, Value,
    libraries::{Libraries, Library},
};
use loom_tools::{
    check::Environment,
    protocol::{Fields, encode},
};
use std::{
    path::Path,
    sync::{
        Arc,
        mpsc::{Sender, channel},
    },
};

/// A question for the host's page, sent by the runner's thread to the thread that made the request.
pub(super) struct Question {
    page: u64,
    kind: u32,
    request: Vec<u8>,
    answer: Sender<Option<Vec<u8>>>,
}

impl Question {
    /// Runs the page's callback.
    pub(super) fn answer(mut self) {
        let reply = crate::page::asker(self.page).and_then(|asker| {
            asker.ask_with(self.kind, &mut self.request, |reply| Some(reply.to_vec()))
        });
        let _ = self.answer.send(reply);
    }
}

/// Puts one question to `page` and waits for its answer.
fn ask(questions: &Sender<Question>, page: u64, kind: u32, request: Vec<u8>) -> Option<Vec<u8>> {
    let (answer, answered) = channel();
    questions.send(Question { page, kind, request, answer }).ok()?;
    answered.recv().ok()?
}

/// A call of a host function: its name and then its arguments, as a page asks them.
fn function_request(name: &str, args: &[Value]) -> Option<Vec<u8>> {
    fn length(out: &mut Vec<u8>, n: usize) -> Option<()> {
        out.extend(u32::try_from(n).ok()?.to_le_bytes());
        Some(())
    }
    fn text(out: &mut Vec<u8>, text: &str) -> Option<()> {
        length(out, text.len())?;
        out.extend(text.as_bytes());
        Some(())
    }
    fn value(out: &mut Vec<u8>, item: &Value) -> Option<()> {
        match item {
            Value::Null => out.push(0),
            Value::Bool(b) => out.push(1 + u8::from(*b)),
            Value::Int(n) => {
                out.push(3);
                out.extend(n.to_le_bytes());
            }
            Value::Double(n) => {
                out.push(4);
                out.extend(n.to_le_bytes());
            }
            Value::String(string) => {
                out.push(5);
                text(out, string)?;
            }
            Value::List(items) => {
                out.push(6);
                length(out, items.len())?;
                for item in items.iter() {
                    value(out, item)?;
                }
            }
            Value::Record(record) => {
                out.push(7);
                length(out, record.iter().count())?;
                for (key, item) in record.iter() {
                    text(out, key)?;
                    value(out, item)?;
                }
            }
            Value::LongList(_) => return None,
        }
        Some(())
    }
    let mut out = Vec::new();
    text(&mut out, name)?;
    length(&mut out, args.len())?;
    for item in args {
        value(&mut out, item)?;
    }
    Some(out)
}

/// The pure functions of the host behind `page`.
fn functions(questions: &Sender<Question>, page: u64) -> loom_tools::check::HostFunctions {
    let questions = std::sync::Mutex::new(questions.clone());
    Arc::new(move |name, args| {
        let request = function_request(name, args)?;
        ask(&*questions.lock().ok()?, page, crate::page::host::FUNCTION, request)
    })
}

pub(super) fn field<'a>(request: &'a Value, key: &str) -> Result<&'a str, String> {
    request.string(key).ok_or_else(|| format!("missing {key}"))
}

pub(super) fn environment(request: &Value) -> Result<Environment, String> {
    let mut env = Environment::default();
    if let Some(libraries) = request.field("libraries").as_list() {
        env.libraries = Libraries::default();
        for raw in libraries {
            env.libraries.declare(Library::from_json(&encode(raw))?);
        }
    }
    if let Some(modules) = request.field("modules").as_record() {
        for (id, text) in modules.iter() {
            env.modules.insert(
                id.to_string(),
                text.as_str().ok_or("invalid module")?.to_owned(),
            );
        }
    }
    if let Some(source) = request.string("prelude") {
        env.prelude = Some(Prelude::parse(source).map_err(|e| e.to_string())?);
    }
    env.trust = match request.string("trust").unwrap_or("app") {
        "app" => loom_compiler::Trust::App,
        "user" => loom_compiler::Trust::User,
        "untrusted" => loom_compiler::Trust::Untrusted,
        _ => return Err("invalid trust".into()),
    };
    if request.contains("strings") {
        env.strings.extend(super::table(request)?);
    }
    if let Some(directory) = request.string("themes") {
        env.themes = loom_tools::theme_export::themes(Path::new(directory)).into();
    }
    Ok(env)
}

pub(super) fn call(
    request: &Value,
    questions: &Sender<Question>,
) -> Option<Result<String, String>> {
    Some(match request.string("operation")? {
        "test" => test(request, questions),
        "contractTest" => contract(request),
        "measureBudget" => budget(request, questions),
        _ => return None,
    })
}

/// What a page is run with: `source` stands in for the screen on disk, and with `host`, the id of
/// an open page, the pure functions that no scenario mocks are asked of it.
fn running(request: &Value, questions: &Sender<Question>) -> Result<Environment, String> {
    let mut env = environment(request)?;
    env.source = request.string("source").map(str::to_owned);
    env.functions = request
        .integer("host")
        .and_then(|page| u64::try_from(page).ok())
        .map(|page| functions(questions, page));
    Ok(env)
}

/// The tests beside one screen or in a folder.
fn test(request: &Value, questions: &Sender<Question>) -> Result<String, String> {
    let mut env = running(request, questions)?;
    env.invoke = request
        .contains("invoke")
        .then(|| request.field("invoke").clone());
    let path = Path::new(field(request, "path")?);
    loom_tools::runner::run(
        path,
        &env,
        request.string("filter"),
        request.string("scenario"),
    )
    .map(|report| report.json())
}

/// One component against its contract. Without a `reference` the prelude is compared with itself.
fn contract(request: &Value) -> Result<String, String> {
    let source = field(request, "prelude")?;
    let prelude = Prelude::parse(source).map_err(|e| e.to_string())?;
    let report = loom_tools::runner::contracts::test(
        request.field("contract"),
        Some(&prelude),
        Some(request.string("reference").unwrap_or(source)),
        source,
    )?;
    Ok(encode(&report))
}

/// What a page costs in one scenario, against its budget.
fn budget(request: &Value, questions: &Sender<Question>) -> Result<String, String> {
    let (mut report, passed) = loom_tools::runner::budget::measure(
        Path::new(field(request, "path")?),
        &running(request, questions)?,
        request.string("scenario").unwrap_or("default"),
    )?;
    report.set("passed", Value::Bool(passed));
    Ok(encode(&Value::Record(report)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use loom_tools::protocol::object;

    fn call(request: &Value) -> Option<Result<String, String>> {
        super::call(request, &channel().0)
    }

    static PRICED_ON: std::sync::Mutex<Vec<std::thread::ThreadId>> = std::sync::Mutex::new(Vec::new());

    /// A page whose host has written `shop.price` itself, as an app does in Swift.
    extern "C" fn shop(host: u64, kind: u32, request: u64, length: usize) {
        if kind != crate::page::host::FUNCTION {
            return crate::page::host::tests::native(host, kind, request, length);
        }
        let question = crate::find::<Vec<u8>>(request).unwrap();
        let asked = function_request("shop.price", &[Value::string("7")]).unwrap();
        if **question != asked {
            return;
        }
        PRICED_ON.lock().unwrap().push(std::thread::current().id());
        let answer = [b"LPI1".as_slice(), &[5], &2u32.to_le_bytes(), b"$7"].concat();
        assert!(crate::page::host::answer(request, Some(&answer)));
    }

    #[test]
    fn a_function_of_the_host_is_asked_of_its_page_on_the_calling_thread() {
        let blank = crate::page::motion_tests::test_document(r#"Text("")"#);
        let opening = crate::page::host::tests::opening();
        let asker = crate::page::host::Asker::new(1, shop);
        let page = crate::page::open_hosted(Some(&blank), 2, Some(&opening), asker).id;
        assert_ne!(page, 0);

        let folder = super::super::support::Folder::new();
        std::fs::write(folder.join("card.loom"), "import shop\nText(shop.price(\"7\")).id(\"price\")").unwrap();
        std::fs::write(
            folder.join("card.test.loom"),
            "test \"the price is the host's\" {\n    expect(element(\"price\").text == \"$7\")\n}\n",
        )
        .unwrap();
        let libraries = loom_compiler::json::parse(
            r#"[{"name":"shop","functions":[{"name":"shop.price","parameters":["item"]}]}]"#,
        )
        .unwrap();
        let passed = |host: Option<u64>| {
            let mut request = loom_compiler::Record::empty();
            request.set("operation", Value::string("test"));
            request.set("path", Value::string(folder.join("card.test.loom").to_str().unwrap()));
            request.set("libraries", libraries.clone());
            if let Some(host) = host {
                request.set("host", Value::Int(host as i64));
            }
            let mut input = String::new();
            loom_compiler::json::write_value(&Value::Record(request), &mut input);
            let answer = crate::language_server::request(0, input.as_bytes());
            let answer = crate::find::<Vec<u8>>(answer.id).unwrap();
            assert_eq!(answer[0], 0, "{}", String::from_utf8_lossy(&answer[1..]));
            let report = loom_compiler::json::parse(std::str::from_utf8(&answer[1..]).unwrap()).unwrap();
            (report.field("passed") == &Value::Int(1), String::from_utf8_lossy(&answer[1..]).into_owned())
        };
        let (held, report) = passed(Some(page));
        assert!(held, "{report}");
        let asked = PRICED_ON.lock().unwrap().clone();
        assert!(!asked.is_empty());
        assert!(asked.iter().all(|&thread| thread == std::thread::current().id()));
        assert!(!passed(None).0);

        let ask = |fields: [(&str, Value); 4]| {
            let mut input = String::new();
            loom_compiler::json::write_value(&object(fields), &mut input);
            let answer = crate::language_server::request(0, input.as_bytes());
            let answer = crate::find::<Vec<u8>>(answer.id).unwrap();
            assert_eq!(answer[0], 0, "{}", String::from_utf8_lossy(&answer[1..]));
        };
        PRICED_ON.lock().unwrap().clear();
        let file = folder.join("card.loom");
        ask([
            ("operation", Value::string("measureBudget")),
            ("path", Value::string(file.to_str().unwrap())),
            ("libraries", libraries.clone()),
            ("host", Value::Int(page as i64)),
        ]);
        assert!(!PRICED_ON.lock().unwrap().is_empty());
    }

    #[test]
    fn test_runs_a_hosted_folder_after_the_invoke_handler() {
        let folder = super::super::support::Folder::new();
        let file = folder.join("card.loom");
        std::fs::write(&file, "state point = \"\"\non invoke(context) { point = context.point }\nText(point).id(\"point\")\n").unwrap();
        std::fs::write(
            folder.join("card.test.loom"),
            "test \"the context arrives\" {\n    expect(element(\"point\").text == \"settings\")\n}\n",
        )
        .unwrap();
        let run = |context: Option<Value>| {
            let mut request = loom_compiler::Record::empty();
            request.set("operation", Value::string("test"));
            request.set(
                "path",
                Value::string(folder.join("card.test.loom").to_str().unwrap()),
            );
            request.set("trust", Value::string("user"));
            if let Some(context) = context {
                request.set("invoke", context);
            }
            let request = Value::Record(request);
            loom_compiler::json::parse(&call(&request).unwrap().unwrap()).unwrap()
        };
        let report = run(Some(object([("point", Value::string("settings"))])));
        assert_eq!(report.field("failed"), &Value::Int(0));
        assert_eq!(report.field("passed"), &Value::Int(1));
        assert_eq!(run(None).field("failed"), &Value::Int(1));
    }

    #[test]
    fn a_component_and_a_page_are_measured_without_the_language_server() {
        let ask =
            |request: Value| loom_compiler::json::parse(&call(&request).unwrap().unwrap()).unwrap();
        let contract = loom_compiler::json::parse(r#"{"name":"Probe","family":"test","version":1,"summary":"","parameters":[],"sample":"","ids":["press"],"events":{}}"#).unwrap();
        let report = ask(object([
            ("operation", Value::string("contractTest")),
            ("contract", contract),
            (
                "prelude",
                Value::string(r#"component Probe() { Text("Open").id("press") }"#),
            ),
        ]));
        assert_eq!(report.field("passed"), &Value::Bool(true));

        let folder = super::super::support::Folder::new();
        let file = folder.join("card.loom");
        std::fs::write(&file, r#"Text("hello")"#).unwrap();
        let report = ask(object([
            ("operation", Value::string("measureBudget")),
            ("path", Value::string(file.to_str().unwrap())),
        ]));
        assert_eq!(report.field("kind"), &Value::string("screen"));
    }
}
