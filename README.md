switches the active Spark version by pointing `SPARK_HOME` at one of the subfolders in `C:\Data\spark`.

**Usage**
```
\Set-Spark.ps1                              # list versions, * marks the current one
.\Set-Spark.ps1 spark-3.5.1-bin-hadoop3      # exact folder name
.\Set-Spark.ps1 3.5.1                        # partial name, if it matches only one folder
.\Set-Spark.ps1 3.5.1 -Machine               # system-wide (needs an admin PowerShell)
```
**What it does**

- Sets `SPARK_HOME` to the chosen folder. It defaults to your user environment, so no admin rights are needed.
- Removes old hard-coded Spark `bin` entries under `C:\Data\spark` from `PATH` and makes sure a single `%SPARK_HOME%\bin` entry is present. After the first run, only `SPARK_HOME` changes on later switches.
- Edits `PATH` through the registry as an expandable string, so your other `%VAR%` entries are not flattened.
- Updates your current PowerShell session as well, so you can run `spark-submit --version` right away. Already-open terminals and apps (VS Code, IDEs, Jupyter) need a restart to see the change.
- Errors out if the name is ambiguous or the folder has no `bin` directory.
- Warns if `SPARK_HOME` is also set at the other scope, since a leftover system-level value can cause confusion.

**Setup tips**

- If scripts are blocked, run it once with `powershell -ExecutionPolicy Bypass -File .\Set-Spark.ps1 3.5.1`, or allow it permanently with `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.
- For a quick global command, put the script in a folder on your `PATH` and add `function sps { & "C:\Tools\Set-Spark.ps1" @args }` to your `$PROFILE`.
- If you also keep separate Hadoop/winutils or `JAVA_HOME` per Spark version, I can extend the script to switch those too. A small mapping of Spark folder to Java/Hadoop paths would be enough.
