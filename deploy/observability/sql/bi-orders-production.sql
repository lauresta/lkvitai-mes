-- Read-only views for the Grafana dashboard «Užsakymai ir gamyba» (datasource mssql-bi, login grafana_ro).
-- Database: LKVITAIDBV1SQL on lkvitai-mssql. Run as sa. Safe to re-run.
--
-- The logic mirrors src/Modules/Sales/LKvitai.MES.Modules.Sales.Infrastructure/Sql/SqlSalesReports.cs
-- (reports `production` and `work`; `payments` is covered by bi.vIncomesPayments, orders by bi.vIncomesOrders).
-- When that file changes, change these views too and re-check one closed month against Cikada reports.
-- Like the C# definitions, these views do NOT exclude the TES branch (the reports do not); only `payments` does.

IF SCHEMA_ID(N'bi') IS NULL EXEC(N'CREATE SCHEMA bi AUTHORIZATION dbo');
GO

-- One row per (blind x report type x report series x first-movement row), exactly the FROM of report `production`.
-- A product counts once per report type it maps to, so sum only per ReportType/Unit.
CREATE OR ALTER VIEW bi.vProduction AS
SELECT mm.dtMinDate                                   AS MovedAt,
       CAST(mm.dtMinDate AS date)                     AS MoveDate,
       rt.sReportTypeName                             AS ReportType,
       CASE rt.iUnitID WHEN 1 THEN N'vnt' WHEN 2 THEN N'm (plotis)' WHEN 3 THEN N'm (aukštis)' WHEN 4 THEN N'm²' END AS Unit,
       rs.sReportSeriesName                           AS ReportSeries,
       s.Busena                                       AS State,
       CASE rt.iUnitID WHEN 1 THEN b.dBlindQuantity
                       WHEN 2 THEN b.dBlindWidth * b.dBlindQuantity
                       WHEN 3 THEN b.dBlindHeight * b.dBlindQuantity
                       WHEN 4 THEN b.dBlindWidth * b.dBlindHeight * b.dBlindQuantity END AS Quantity,
       b.dBlindQuantity                               AS Pieces
FROM rpt.qrOrderedBlinds AS b
INNER JOIN rpt.TCR_BlindTypes_ReportTypes AS btr ON b.iBlindTypeID = btr.iBlindTypeID
INNER JOIN rpt.TBD_ReportsTypes AS rt            ON btr.iReportTypeID = rt.iReportTypeID
INNER JOIN rpt.TCR_OrderSeries_ReportSeries AS osr ON b.iOrderSeriesID = osr.iOrderSeriesID
INNER JOIN rpt.TBD_ReportsSeries AS rs           ON osr.iReportSeriesID = rs.iReportSeriesID
INNER JOIN rpt.selBlindsMovementsMinDate AS mm   ON b.sBlindBarCode = mm.sBarCode
INNER JOIN dbo.Zinynas_busenos AS s              ON mm.iStateID = s.BusenosID;
GO

-- One row per accrual (duty x employee x order), exactly the FROM of report `work`.
CREATE OR ALTER VIEW bi.vWork AS
SELECT x.dtAccuiranceDate                              AS AccruedAt,
       CAST(x.dtAccuiranceDate AS date)                AS AccrualDate,
       d.sName                                         AS Duty,
       e.DarbuotojoPavadinimas                         AS Employee,
       ISNULL(NULLIF(LTRIM(RTRIM(f.sCode)), N''), N'F' + CAST(f.FilialoID AS nvarchar(10))) AS BranchCode,
       f.FilialoPavadinimas                            AS BranchName,
       g.Name                                          AS SalaryGroup,
       ISNULL(x.dAccuiredAmount, 0) * v.Kursas         AS AmountEur,
       x.dAccuiredOrderQuanity                         AS Orders,
       x.dAccuiredBlindsQuanity                        AS Products,
       ISNULL(sr.UzsakymoSerijaPav, N'') + N'-' + CAST(u.UzsakymoNumeris AS nvarchar(20))
           + N'-' + ISNULL(u.UzsakymoGrupe, N'')       AS OrderNo
FROM dbo.TCR_OrdersDutiesEmployees AS x
INNER JOIN dbo.Zinynas_darbuotojai AS e ON x.iEmployeeID = e.DarbuotojoID
INNER JOIN dbo.TBD_Duties AS d          ON x.iDutyID = d.iDutyID
INNER JOIN dbo.Uzsakymai AS u           ON x.iOrderID = u.UzsakymasID
INNER JOIN dbo.Zinynas_UzsakymoSerijos AS sr ON u.UzsakymoSerija = sr.UzsakymoSerijaID
INNER JOIN dbo.Zinynas_filialai AS f    ON sr.FilialoID = f.FilialoID
INNER JOIN dbo.DIC_SeriesGroupForSalaryReport AS g ON sr.SeriesGroupForSalaryReport = g.ID
INNER JOIN dbo.Zinynas_valiutos AS v    ON f.iCurrencyID = v.ValiutosID;
GO

-- Grants: none beyond the existing ones. grafana_ro has SELECT ON SCHEMA::bi in LKVITAIDBV1SQL; the views read only
-- dbo.* and rpt.* objects of the same database (all owned by dbo), so ownership chaining applies and no extra grant is needed
-- (verified by querying both views as grafana_ro through Grafana). bi.vIncomesOrders still needs the MTTools grants
-- documented in bi-incomes.sql.
