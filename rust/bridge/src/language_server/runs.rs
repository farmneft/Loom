//! The runner in a host's own process: the tests, component contracts and budgets of a page.

use loom_compiler::{
    Prelude, Value,
    libraries::{Libraries, Library},
};
use loom_tools::{
    check::Environment,
    protocol::{Fields, encode},
};
use std::path::Path;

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

pub(super) fn call(request: &Value) -> Option<Result<String, String>> {
    Some(match request.string("operation")? {
        "test" => test(request),
        "contractTest" => contract(request),
        "measureBudget" => budget(request),
        _ => return None,
    })
}

/// The tests beside one screen or in a folder.
fn test(request: &Value) -> Result<String, String> {
    let mut env = environment(request)?;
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
fn budget(request: &Value) -> Result<String, String> {
    let (mut report, passed) = loom_tools::runner::budget::measure(
        Path::new(field(request, "path")?),
        &environment(request)?,
        request.string("scenario").unwrap_or("default"),
    )?;
    report.set("passed", Value::Bool(passed));
    Ok(encode(&Value::Record(report)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use loom_tools::protocol::object;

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
