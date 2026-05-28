<!--
  ~ Licensed to the Apache Software Foundation (ASF) under one
  ~ or more contributor license agreements.  See the NOTICE file
  ~ distributed with this work for additional information
  ~ regarding copyright ownership.  The ASF licenses this file
  ~ to you under the Apache License, Version 2.0 (the
  ~ "License"); you may not use this file except in compliance
  ~ with the License.  You may obtain a copy of the License at
  ~
  ~   http://www.apache.org/licenses/LICENSE-2.0
  ~
  ~ Unless required by applicable law or agreed to in writing,
  ~ software distributed under the License is distributed on an
  ~ "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
  ~ KIND, either express or implied.  See the License for the
  ~ specific language governing permissions and limitations
  ~ under the License.
  -->


# Apache Druid

Real-time analytics database. Java, Maven, multi-module project.

## Key Modules

- `processing/`: Core query processing, aggregation, data structures
- `server/`: Common server functionality, HTTP services
- `sql/`: SQL planning (Calcite), SQL-to-native translation
- `indexing-service/`: Task framework, ingestion coordination
- `multi-stage-query/`: MSQ engine
- `extensions-core/`: Core extensions (S3, Kafka, Kinesis, Parquet, DataSketches, etc.)
- `web-console/`: React/TypeScript management UI
- `quidem-ut/`: SQL query testing framework

## Code Style

- Read `dev/style-conventions.md` for conventions.
- Forbidden APIs: `codestyle/druid-forbidden-apis.txt`.
- **Always use `final`** for fields and variables that are not reassigned.
- End every file with a newline.
- Don't format changes unnecessarily.

## Running Tests

Use these flags for faster tests: `-Pskip-static-checks -Dweb.console.skip=true -T1C`

**Single test method:**
```
mvn test -pl sql -am -Dtest="org.apache.druid.sql.calcite.CalciteQueryTest#testFoo" -Dsurefire.failIfNoSpecifiedTests=false -Pskip-static-checks -Dweb.console.skip=true -T1C
```

**All tests in a package:**
```
mvn test -pl sql -am -Dtest="org.apache.druid.sql.**" -Dsurefire.failIfNoSpecifiedTests=false -Pskip-static-checks -Dweb.console.skip=true -T1C
```

**Quidem (.iq) tests:**

To run `sql/src/test/quidem/org.apache.druid.quidem.SqlQuidemTest/numMerge.iq`:

```
mvn test -pl sql -am -Dtest="org.apache.druid.sql.calcite.SqlQuidemTest" -Dquidem.filter=numMerge -Dsurefire.failIfNoSpecifiedTests=false -Pskip-static-checks -Dweb.console.skip=true -T1C
```

To run `quidem-ut/src/test/quidem/org.apache.druid.quidem.QTest/qaWin/basics_group_by.all.iq`:

```
mvn test -pl quidem-ut -am -Dtest="org.apache.druid.quidem.QTest" -Dquidem.filter=qaWin/basics_group_by.all -Dsurefire.failIfNoSpecifiedTests=false -Pskip-static-checks -Dweb.console.skip=true -T1C
```

Always use `-Dquidem.filter` to avoid running the full suite. To run multiple tests, use commas like
`-Dquidem.filter=file1,file2,file3` or use wildcards like `-Dquidem.filter=join*`. Include subdirectory names if
present, such as `-Dquidem.filter=qaWin/**`.


### Web Console Development

Refer to `web-console/README.md` for general instructions on developing the web console.

Run `npm run test-unit` from the `web-console/` directory to verify your work. Before doing this for the first time
in a fresh checkout, you will also need to run `npm install`.

Run `npm run autofix` from the `web-console/` directory to fix formatting issues.

### Documentation

- When updating Markdown tables in `docs/`, preserve the existing table formatting.
- Use backquotes for any code references. e.g., `serverPriorityToReplicas`, `ioConfig`.
- Run `npm run spellcheck` from the `website/` directory to verify doc updates and update the `.spelling` file if needed.

## Cursor Cloud specific instructions

### Network restrictions

The Cloud Agent VM blocks outbound HTTPS to most Maven repositories except Maven Central
(`repo.maven.apache.org`). The following repos referenced in the root `pom.xml` are unreachable:

- `repository.mulesoft.org` (hosts `org.hyperic:sigar`)
- `packages.confluent.io` (hosts Confluent/Kafka Schema Registry client)
- `repository.apache.org/snapshots`

A `~/.m2/settings.xml` mirrors these to Maven Central so builds don't hang, and a stub
`org.hyperic:sigar:1.6.5.132` JAR is installed into the local Maven repo (the real library
is only used for deprecated `SysMonitor` metrics). Modules that depend on Confluent
(`extensions-core/protobuf-extensions`, `extensions-core/avro-extensions`) must be excluded
from full builds:

```
mvn install -Pskip-static-checks -Dweb.console.skip=true -T1C -DskipTests \
  -pl '!extensions-core/protobuf-extensions,!extensions-core/avro-extensions,!benchmarks,!quidem-ut,!embedded-tests'
```

### Running the Druid quickstart from source

After a successful build, runtime JARs are copied to `examples/lib/` via:

```
cd services && mvn dependency:copy-dependencies -DoutputDirectory=/workspace/examples/lib -DincludeScope=runtime -q
cp target/druid-services-*.jar /workspace/examples/lib/
```

Start the nano-quickstart cluster (ZK + 5 Druid services) from the `examples/` directory:

```
cd /workspace/examples
bin/run-zk conf &
bin/run-druid coordinator-overlord conf/druid/single-server/nano-quickstart "-Ddruid.extensions.loadList=[]" &
bin/run-druid broker conf/druid/single-server/nano-quickstart "-Ddruid.extensions.loadList=[]" &
bin/run-druid router conf/druid/single-server/nano-quickstart "-Ddruid.extensions.loadList=[]" &
bin/run-druid historical conf/druid/single-server/nano-quickstart "-Ddruid.extensions.loadList=[]" &
bin/run-druid middleManager conf/druid/single-server/nano-quickstart "-Ddruid.extensions.loadList=[]" &
```

Services: Coordinator `:8081`, Broker `:8082`, Historical `:8083`, Router/Console `:8888`, MiddleManager `:8091`.

Pass `-Ddruid.extensions.loadList=[]` to skip extension loading (avoids missing extension JARs).
To load extensions, populate `examples/extensions/<ext-name>/` directories first.
