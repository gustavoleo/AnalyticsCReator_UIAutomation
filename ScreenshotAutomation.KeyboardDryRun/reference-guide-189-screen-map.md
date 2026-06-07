# Reference Guide 189 Screen Map

Generated: 2026-06-06

## Summary

- Workbook topics: `189`
- Route records: `189`
- Screenshot route recipes: `186`
- No-screenshot exceptions: `3`
- Missing route recipes: `0`
- Same-screen rule: rows with the same source/signature should be the same screen; only the variant field/value should change.

## No-Screenshot Exceptions

| Row | Reference path | Reason |
|---:|---|---|
| 5 | Reference -> User interface -> Toolbar -> Common information | User correction on 2026-06-06: Common Information is only a reference page and has no image/screenshot associated with it. |
| 15 | Reference -> User interface -> Navigation tree -> Common information | User correction on 2026-06-06: Common Information is only a reference page and has no image/screenshot associated with it. |
| 34 | Reference -> User interface -> Dataflow diagram -> Common information | User correction on 2026-06-06: Common Information is only a reference page and has no image/screenshot associated with it. |

## Screen Groups

| Rows | Section | Source | Buttons | Variables | Variant field | Topics |
|---:|---|---|---:|---:|---|---|
| 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32 | user-interface/navigation-tree/main-window-tree | `AnalyticsCreator.Frontend/MainWindow.xaml` | 376 | 5 | navigation_tree_topic | Common information, Connectors, Layers, Packages, Indexes, Roles, Galaxies, Hierarchies, Partitions, Parameters, Macros, Object scripts, Filters, Predefined transformations, Snapshots, Deployments, Groups, Models |
| 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47 | user-interface/dataflow-diagram/architecture | `AnalyticsCreator.Frontend/Architecture.xaml` | 82 | 0 | diagram_topic | Common information, Search, Filters, Object groups, Layers, Source, Table, Transformation, Fact, Dimension, Import, Historization, Persisting, Export |
| 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150 | entity-types/connector-types/detail-connectors | `AnalyticsCreator.Frontend/DetailPages/DetailConnectors.xaml` | 5 | 25 | connector_type | MSSQL, Oracle, CSV, Excel, Access, OLEDB, SAP, ODBC, Direct, OLEDB.NET, Azure BLOB, Odata |
| 158, 159, 160, 161, 162, 163, 164, 165, 166 | entity-types/table-types/detail-objects | `AnalyticsCreator.Frontend/DetailPages/DetailObjects.xaml` | 4 | 97 | table_type | Import table, Historizised table, Persisting table, Externally filled table, Fact table, Dimension table, DataVault Hub, DataVault Satellite, DataVault Link |
| 5, 6, 7, 8, 9, 10, 11, 12, 13 | user-interface/toolbar/main-window-ribbon | `AnalyticsCreator.Frontend/MainWindow.xaml` | 376 | 5 | toolbar_topic | Common information, File, Sources, DWH, Data mart, ETL, Deployment, Options, Help |
| 188, 189, 190, 191, 192, 193, 194 | entity-types/package-types/detail-packages | `AnalyticsCreator.Frontend/DetailPages/DetailPackages.xaml` | 5 | 16 | package_type | Import, Historization, Persisting, Workflow, Script, Exports, External |
| 196, 197, 198, 199, 200, 201, 202 | entity-types/sql-script-types/detail-script | `AnalyticsCreator.Frontend/DetailPages/DetailScript.xaml` | 2 | 12 | sql_script_type | Pre-creation, Post-creation, Pre-workflow, Post-workflow, Pre-deployment, Post-deployment, Repository extension |
| 168, 169, 170, 171, 172, 173, 174 | entity-types/transformation-types/detail-transformations | `AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml` | 9 | 70 | transformation_type | Regular transformation, Manual transformation, External transformation, Script transformation, Datamart transformation, Union transformation, Direct-connector transformation |
| 182, 183, 184, 185, 186 | entity-types/join-historization-types/detail-references | `AnalyticsCreator.Frontend/DetailPages/DetailReferences.xaml` | 2 | 24 | join_historization_type | None, Actual, Historical_from, Historical_to, Full |
| 152, 153, 154, 155, 156 | entity-types/source-types/detail-source | `AnalyticsCreator.Frontend/DetailPages/DetailSource.xaml` | 5 | 51 | source_type | Table, VIEW, Query, SAP_DELTAQ, SAP_ODP |
| 176, 177, 178, 179, 180 | entity-types/transformation-historization-types/detail-transformations | `AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml` | 9 | 70 | transformation_historization_type | FullHist, SnapshotHist, Snapshot, ActualOnly, None |
| 204, 205, 206, 207, 208 | entity-types/schema-types/config-schemas | `AnalyticsCreator.Frontend/SearchPages/ConfigSchemas.xaml` | 4 | 7 | schema_type | Staging, Persisted staging, Transformation, Core, Datamart |
| 136 | user-interface/wizards/run-object-script | `AnalyticsCreator.Frontend/Assistents/AssistentRunScript.xaml` | 2 | 8 |  | Run object script |
| 126 | user-interface/wizards/dwh-wizard | `AnalyticsCreator.Frontend/Assistents/Assistent_NewDWH.xaml` | 12 | 89 |  | DWH wizard |
| 125 | user-interface/wizards/create-calendar-dimension | `AnalyticsCreator.Frontend/Assistents/Assistent_NewDateTrans.xaml` | 4 | 7 |  | Create calendar dimension |
| 127 | user-interface/wizards/create-export | `AnalyticsCreator.Frontend/Assistents/Assistent_NewExport.xaml` | 2 | 4 |  | Create export |
| 128 | user-interface/wizards/create-historization | `AnalyticsCreator.Frontend/Assistents/Assistent_NewHist.xaml` | 2 | 10 |  | Create historization |
| 129 | user-interface/wizards/create-import | `AnalyticsCreator.Frontend/Assistents/Assistent_NewImp.xaml` | 2 | 4 |  | Create import |
| 130 | user-interface/wizards/persist-transformation | `AnalyticsCreator.Frontend/Assistents/Assistent_NewPers.xaml` | 2 | 6 |  | Persist transformation |
| 131 | user-interface/wizards/create-snapshot-dimension | `AnalyticsCreator.Frontend/Assistents/Assistent_NewSnapshotTrans.xaml` | 4 | 4 |  | Create snapshot dimension |
| 132 | user-interface/wizards/create-source | `AnalyticsCreator.Frontend/Assistents/Assistent_NewSource.xaml` | 6 | 31 |  | Create source |
| 133 | user-interface/wizards/create-time-dimension | `AnalyticsCreator.Frontend/Assistents/Assistent_NewTimeTrans.xaml` | 4 | 6 |  | Create time dimension |
| 134 | user-interface/wizards/create-transformation | `AnalyticsCreator.Frontend/Assistents/Assistent_NewTransformation.xaml` | 17 | 41 |  | Create transformation |
| 135 | user-interface/wizards/create-datavault-object | `AnalyticsCreator.Frontend/Assistents/Assistent_NewVault.xaml` | 2 | 13 |  | Create DataVault object |
| 49 | user-interface/pages/connector | `AnalyticsCreator.Frontend/DetailPages/DetailConnectors.xaml` | 5 | 25 |  | Connector |
| 50 | user-interface/pages/export | `AnalyticsCreator.Frontend/DetailPages/DetailExport.xaml` | 12 | 37 |  | Export |
| 51 | user-interface/pages/olap-hierarchy | `AnalyticsCreator.Frontend/DetailPages/DetailHierarchies.xaml` | 2 | 9 |  | OLAP Hierarchy |
| 52 | user-interface/pages/historization | `AnalyticsCreator.Frontend/DetailPages/DetailHist.xaml` | 15 | 67 |  | Historization |
| 53 | user-interface/pages/import | `AnalyticsCreator.Frontend/DetailPages/DetailImp.xaml` | 11 | 38 |  | Import |
| 54 | user-interface/pages/index | `AnalyticsCreator.Frontend/DetailPages/DetailIndexes.xaml` | 2 | 14 |  | Index |
| 55 | user-interface/pages/macro | `AnalyticsCreator.Frontend/DetailPages/DetailMacros.xaml` | 2 | 5 |  | Macro |
| 56 | user-interface/pages/model-dimension | `AnalyticsCreator.Frontend/DetailPages/DetailModDimensions.xaml` | 2 | 10 |  | Model Dimension |
| 57 | user-interface/pages/model-fact | `AnalyticsCreator.Frontend/DetailPages/DetailModFacts.xaml` | 2 | 13 |  | Model Fact |
| 59 | user-interface/pages/object-script | `AnalyticsCreator.Frontend/DetailPages/DetailObjectScripts.xaml` | 3 | 8 |  | Object script |
| 58 | user-interface/pages/table | `AnalyticsCreator.Frontend/DetailPages/DetailObjects.xaml` | 4 | 97 |  | Table |
| 60 | user-interface/pages/package | `AnalyticsCreator.Frontend/DetailPages/DetailPackages.xaml` | 5 | 16 |  | Package |
| 61 | user-interface/pages/olap-partition | `AnalyticsCreator.Frontend/DetailPages/DetailPartitions.xaml` | 2 | 4 |  | OLAP Partition |
| 62 | user-interface/pages/persisting | `AnalyticsCreator.Frontend/DetailPages/DetailPers.xaml` | 2 | 19 |  | Persisting |
| 63 | user-interface/pages/predefined-transformation | `AnalyticsCreator.Frontend/DetailPages/DetailPredefinedTransformations.xaml` | 3 | 6 |  | Predefined transformation |
| 64 | user-interface/pages/table-reference | `AnalyticsCreator.Frontend/DetailPages/DetailReferences.xaml` | 2 | 24 |  | Table reference |
| 65 | user-interface/pages/olap-role | `AnalyticsCreator.Frontend/DetailPages/DetailRoles.xaml` | 2 | 42 |  | OLAP role |
| 66 | user-interface/pages/sql-script | `AnalyticsCreator.Frontend/DetailPages/DetailScript.xaml` | 2 | 12 |  | SQL Script |
| 67 | user-interface/pages/snapshot-group | `AnalyticsCreator.Frontend/DetailPages/DetailSnapshotGroup.xaml` | 2 | 4 |  | Snapshot group |
| 68 | user-interface/pages/snapshot | `AnalyticsCreator.Frontend/DetailPages/DetailSnapshots.xaml` | 2 | 3 |  | Snapshot |
| 69 | user-interface/pages/source | `AnalyticsCreator.Frontend/DetailPages/DetailSource.xaml` | 5 | 51 |  | Source |
| 70 | user-interface/pages/source-refererence | `AnalyticsCreator.Frontend/DetailPages/DetailSrcReferences.xaml` | 2 | 18 |  | Source refererence |
| 71 | user-interface/pages/star | `AnalyticsCreator.Frontend/DetailPages/DetailStars.xaml` | 2 | 7 |  | Star |
| 72 | user-interface/pages/transformation | `AnalyticsCreator.Frontend/DetailPages/DetailTransformations.xaml` | 9 | 70 |  | Transformation |
| 73 | user-interface/pages/users-in-user-group | `AnalyticsCreator.Frontend/DetailPages/DetailUserRoles.xaml` | 2 | 4 |  | Users in user group |
| 74 | user-interface/pages/deployment | `AnalyticsCreator.Frontend/DetailPages/NewSSIS.xaml` | 6 | 80 |  | Deployment |
| 107 | user-interface/dialogs/interface-settings | `AnalyticsCreator.Frontend/Dialogs/ACSettings.xaml` | 5 | 28 |  | Interface settings |
| 106 | user-interface/dialogs/about | `AnalyticsCreator.Frontend/Dialogs/About.xaml` | 1 | 0 |  | About |
| 124 | user-interface/wizards/hash-keys | `AnalyticsCreator.Frontend/Dialogs/Assistent_Hash.xaml` | 2 | 3 |  | Hash keys |
| 108 | user-interface/dialogs/dwh-settings | `AnalyticsCreator.Frontend/Dialogs/DWHsettings.xaml` | 3 | 11 |  | DWH settings |
| 110 | user-interface/dialogs/eula | `AnalyticsCreator.Frontend/Dialogs/EULAWindow.xaml` | 3 | 0 |  | EULA |
| 109 | user-interface/dialogs/error-description | `AnalyticsCreator.Frontend/Dialogs/ErrorWindow.xaml` | 1 | 2 |  | Error description |
| 111 | user-interface/dialogs/input-dialog | `AnalyticsCreator.Frontend/Dialogs/InputDialog.xaml` | 2 | 1 |  | Input dialog |
| 112 | user-interface/dialogs/input-dialog-with-dropbox | `AnalyticsCreator.Frontend/Dialogs/InputDialogCombo.xaml` | 2 | 1 |  | Input dialog with dropbox |
| 113 | user-interface/dialogs/open-save-in-cloud | `AnalyticsCreator.Frontend/Dialogs/ListFilesWindow.xaml` | 6 | 3 |  | Open/save in cloud |
| 114 | user-interface/dialogs/login | `AnalyticsCreator.Frontend/Dialogs/LoginWindow.xaml` | 6 | 18 |  | Login |
| 115 | user-interface/dialogs/preview-source-data | `AnalyticsCreator.Frontend/Dialogs/Preview.xaml` | 2 | 4 |  | Preview source data |
| 116 | user-interface/dialogs/upgrade-repository | `AnalyticsCreator.Frontend/Dialogs/PublishDatabase.xaml` | 1 | 1 |  | Upgrade repository |
| 117 | user-interface/dialogs/refresh-source-metadata | `AnalyticsCreator.Frontend/Dialogs/RefreshSources.xaml` | 2 | 9 |  | Refresh source metadata |
| 118 | user-interface/dialogs/search | `AnalyticsCreator.Frontend/Dialogs/SearchDialog.xaml` | 3 | 3 |  | Search |
| 119 | user-interface/dialogs/object-groups | `AnalyticsCreator.Frontend/Dialogs/SearchGroups.xaml` | 4 | 14 |  | Object groups |
| 120 | user-interface/dialogs/tumbnail-diagram | `AnalyticsCreator.Frontend/Dialogs/SmallDiagram.xaml` | 0 | 0 |  | Tumbnail diagram |
| 121 | user-interface/dialogs/source-constraints | `AnalyticsCreator.Frontend/Dialogs/SourceConstraint.xaml` | 2 | 6 |  | Source constraints |
| 122 | user-interface/dialogs/synchronize-dwh | `AnalyticsCreator.Frontend/Dialogs/Synchronise.xaml` | 7 | 16 |  | Synchronize DWH |
| 75 | user-interface/lists/encrypted-strings | `AnalyticsCreator.Frontend/SearchPages/ConfigEncryptedStrings.xaml` | 5 | 6 |  | Encrypted strings |
| 76 | user-interface/lists/galaxies | `AnalyticsCreator.Frontend/SearchPages/ConfigGalaxies.xaml` | 4 | 4 |  | Galaxies |
| 77 | user-interface/lists/layers | `AnalyticsCreator.Frontend/SearchPages/ConfigLayers.xaml` | 4 | 5 |  | Layers |
| 78 | user-interface/lists/models | `AnalyticsCreator.Frontend/SearchPages/ConfigModels.xaml` | 4 | 4 |  | Models |
| 79 | user-interface/lists/schemas | `AnalyticsCreator.Frontend/SearchPages/ConfigSchemas.xaml` | 4 | 7 |  | Schemas |
| 80 | user-interface/lists/connectors | `AnalyticsCreator.Frontend/SearchPages/SearchConnectors.xaml` | 4 | 5 |  | Connectors |
| 81 | user-interface/lists/deploymens | `AnalyticsCreator.Frontend/SearchPages/SearchDeployments.xaml` | 4 | 4 |  | Deploymens |
| 82 | user-interface/lists/exports | `AnalyticsCreator.Frontend/SearchPages/SearchExports.xaml` | 4 | 10 |  | Exports |
| 83 | user-interface/lists/object-group-content | `AnalyticsCreator.Frontend/SearchPages/SearchGroupObjects.xaml` | 4 | 9 |  | Object group content |
| 84 | user-interface/lists/hierarchies | `AnalyticsCreator.Frontend/SearchPages/SearchHierarchies.xaml` | 4 | 6 |  | Hierarchies |
| 85 | user-interface/lists/historizations | `AnalyticsCreator.Frontend/SearchPages/SearchHist.xaml` | 4 | 12 |  | Historizations |
| 86 | user-interface/lists/imports | `AnalyticsCreator.Frontend/SearchPages/SearchImports.xaml` | 4 | 10 |  | Imports |
| 87 | user-interface/lists/indexes | `AnalyticsCreator.Frontend/SearchPages/SearchIndexes.xaml` | 4 | 8 |  | Indexes |
| 88 | user-interface/lists/macros | `AnalyticsCreator.Frontend/SearchPages/SearchMacros.xaml` | 4 | 4 |  | Macros |
| 90 | user-interface/lists/object-scripts | `AnalyticsCreator.Frontend/SearchPages/SearchObjectScript.xaml` | 4 | 5 |  | Object Scripts |
| 89 | user-interface/lists/tables | `AnalyticsCreator.Frontend/SearchPages/SearchObjects.xaml` | 4 | 9 |  | Tables |
| 91 | user-interface/lists/packages | `AnalyticsCreator.Frontend/SearchPages/SearchPackages.xaml` | 4 | 7 |  | Packages |
| 92 | user-interface/lists/parameters | `AnalyticsCreator.Frontend/SearchPages/SearchParameter.xaml` | 4 | 6 |  | Parameters |
| 93 | user-interface/lists/partitions | `AnalyticsCreator.Frontend/SearchPages/SearchPartitions.xaml` | 5 | 4 |  | Partitions |
| 94 | user-interface/lists/predefined-transformations | `AnalyticsCreator.Frontend/SearchPages/SearchPredifinedTransformations.xaml` | 4 | 4 |  | Predefined transformations |
| 95 | user-interface/lists/table-references | `AnalyticsCreator.Frontend/SearchPages/SearchReferences.xaml` | 5 | 16 |  | Table references |
| 96 | user-interface/lists/olap-roles | `AnalyticsCreator.Frontend/SearchPages/SearchRoles.xaml` | 5 | 4 |  | OLAP roles |
| 97 | user-interface/lists/sql-script | `AnalyticsCreator.Frontend/SearchPages/SearchScripts.xaml` | 6 | 6 |  | SQL Script |
| 98 | user-interface/lists/snapshot-groups | `AnalyticsCreator.Frontend/SearchPages/SearchSnapshotGroups.xaml` | 4 | 4 |  | Snapshot groups |
| 99 | user-interface/lists/snapshots | `AnalyticsCreator.Frontend/SearchPages/SearchSnapshots.xaml` | 4 | 5 |  | Snapshots |
| 100 | user-interface/lists/sources | `AnalyticsCreator.Frontend/SearchPages/SearchSources.xaml` | 3 | 9 |  | Sources |
| 101 | user-interface/lists/source-references | `AnalyticsCreator.Frontend/SearchPages/SearchSrcReferences.xaml` | 4 | 11 |  | Source references |
| 102 | user-interface/lists/datamart-stars | `AnalyticsCreator.Frontend/SearchPages/SearchStars.xaml` | 4 | 7 |  | Datamart stars |
| 103 | user-interface/lists/transformations | `AnalyticsCreator.Frontend/SearchPages/SearchTransformations.xaml` | 5 | 7 |  | Transformations |
| 104 | user-interface/lists/user-groups | `AnalyticsCreator.Frontend/SearchPages/SearchUserGroups.xaml` | 5 | 4 |  | User groups |
