use anyhow::{Context, Result, ensure};
use serde_json::json;
use sha2::{Digest, Sha256};
use std::{
    env, fs,
    os::unix::fs::PermissionsExt,
    path::{Path, PathBuf},
    process::Command,
};

pub fn executable() -> Result<PathBuf> {
    Ok(env::current_exe()?.canonicalize()?)
}

pub fn sibling(name: &str) -> Result<Command> {
    Ok(Command::new(executable()?.with_file_name(name)))
}

pub fn bundle(cli: &Path) -> Option<&Path> {
    cli.ancestors()
        .nth(3)
        .filter(|p| p.extension().is_some_and(|s| s == "app"))
}

pub fn describe(root: &Path) -> Result<()> {
    let cli = executable()?;
    let helper = cli.with_file_name("spka-capture");
    let meta = helper
        .symlink_metadata()
        .context("Install the complete spkaloud build")?;
    ensure!(
        meta.is_file() && meta.permissions().mode() & 0o111 != 0,
        "Expected an executable capture helper from the same build"
    );
    if let Some(app) = bundle(&cli) {
        ensure!(
            Command::new("/usr/bin/codesign")
                .args(["--verify", "--deep", "--strict"])
                .arg(app)
                .status()?
                .success(),
            "Incomplete or modified installation"
        );
    }
    let mut build = Sha256::new();
    for path in [&cli, &helper] {
        let mut hash = Sha256::new();
        std::io::copy(&mut fs::File::open(path)?, &mut hash)?;
        build.update(hash.finalize());
    }
    let home = std::path::absolute(root)?;
    let info = json!({
        "version":env!("CARGO_PKG_VERSION"),
        "executable":cli,
        "home":home,
        "build":format!("{:x}",build.finalize()),
        "capabilities":["stop-on-stdin-eof","saved-annotation-ms","annotation-outcomes","review-all","review-user-notes","export-if-revision","review-if-revision","compare-if-revision"]
    });
    println!("{info}");
    Ok(())
}
