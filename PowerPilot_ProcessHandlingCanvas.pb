; Custom process handling table. Kept outside the main file so the popup can
; avoid native ListIcon limitations while the app stays compile-only simple.

#ProcessHandlingCanvasColumnCount = 8

Procedure.i ProcessHandlingCanvasBaseColumnWidth(column.i)
  Select column
    Case 0 : ProcedureReturn 270 ; Process
    Case 1 : ProcedureReturn 62  ; CPU %
    Case 2 : ProcedureReturn 82  ; User slow
    Case 3 : ProcedureReturn 64  ; Auto slow
    Case 4 : ProcedureReturn 68  ; Other slow
    Case 5 : ProcedureReturn 82  ; Keep off
    Case 6 : ProcedureReturn 116 ; State
    Case 7 : ProcedureReturn 58  ; PID
  EndSelect
  ProcedureReturn 0
EndProcedure

Procedure.i ProcessHandlingCanvasBaseTableWidth()
  Protected total.i
  Protected column.i
  For column = 0 To #ProcessHandlingCanvasColumnCount - 1
    total + ProcessHandlingCanvasBaseColumnWidth(column)
  Next
  ProcedureReturn total
EndProcedure

Procedure.i ProcessHandlingCanvasHeaderHeight()
  Protected value.i = UiScaledCoord(28, gUiScale)
  If value < 24 : value = 24 : EndIf
  ProcedureReturn value
EndProcedure

Procedure.i ProcessHandlingCanvasRowHeight()
  Protected value.i = UiScaledCoord(25, gUiScale)
  If value < 22 : value = 22 : EndIf
  ProcedureReturn value
EndProcedure

Procedure.i ProcessHandlingCanvasScrollWidth()
  Protected value.i = UiScaledCoord(10, gUiScale)
  If value < 8 : value = 8 : EndIf
  ProcedureReturn value
EndProcedure

Procedure.i ProcessHandlingCanvasVisibleRowsFor(height.i)
  Protected rows.i
  rows = (height - ProcessHandlingCanvasHeaderHeight()) / ProcessHandlingCanvasRowHeight()
  If rows < 1 : rows = 1 : EndIf
  ProcedureReturn rows
EndProcedure

Procedure.i ProcessHandlingCanvasVisibleRows()
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn 1
  EndIf
  ProcedureReturn ProcessHandlingCanvasVisibleRowsFor(GadgetHeight(#GadgetProcessHandlingList))
EndProcedure

Procedure.i ProcessHandlingCanvasTableWidth(totalWidth.i, visibleRows.i)
  Protected tableWidth.i = totalWidth
  If gProcessHandlingRowCount > visibleRows
    tableWidth - ProcessHandlingCanvasScrollWidth()
  EndIf
  If tableWidth < 1 : tableWidth = 1 : EndIf
  ProcedureReturn tableWidth
EndProcedure

Procedure.i ProcessHandlingCanvasColumnLeftFor(tableWidth.i, column.i)
  Protected left.i
  Protected i.i
  Protected baseTotal.i = ProcessHandlingCanvasBaseTableWidth()
  If column <= 0
    ProcedureReturn 0
  EndIf
  For i = 0 To column - 1
    left + Round((tableWidth * ProcessHandlingCanvasBaseColumnWidth(i)) / baseTotal, #PB_Round_Nearest)
  Next
  If left > tableWidth : left = tableWidth : EndIf
  ProcedureReturn left
EndProcedure

Procedure.i ProcessHandlingCanvasColumnWidthFor(tableWidth.i, column.i)
  Protected left.i = ProcessHandlingCanvasColumnLeftFor(tableWidth, column)
  Protected right.i
  If column >= #ProcessHandlingCanvasColumnCount - 1
    right = tableWidth
  Else
    right = ProcessHandlingCanvasColumnLeftFor(tableWidth, column + 1)
  EndIf
  If right < left : right = left : EndIf
  ProcedureReturn right - left
EndProcedure

Procedure.s ProcessHandlingCanvasFitText(text$, maxWidth.i)
  Protected fitted$ = text$
  Protected suffix$ = "..."
  If maxWidth <= 0
    ProcedureReturn ""
  EndIf
  If TextWidth(fitted$) <= maxWidth
    ProcedureReturn fitted$
  EndIf
  If TextWidth(suffix$) > maxWidth
    ProcedureReturn ""
  EndIf
  While Len(fitted$) > 0 And TextWidth(fitted$ + suffix$) > maxWidth
    fitted$ = Left(fitted$, Len(fitted$) - 1)
  Wend
  ProcedureReturn fitted$ + suffix$
EndProcedure

Procedure ProcessHandlingCanvasDrawText(text$, x.i, y.i, width.i, height.i, color.i, align.i = 0)
  Protected drawText$ = text$
  Protected textX.i
  Protected textY.i
  Protected pad.i = UiScaledCoord(6, gUiScale)
  If width <= 0 Or height <= 0
    ProcedureReturn
  EndIf
  If pad < 3 : pad = 3 : EndIf
  drawText$ = ProcessHandlingCanvasFitText(drawText$, width - (pad * 2))
  Select align
    Case 1
      textX = x + ((width - TextWidth(drawText$)) / 2)
    Case 2
      textX = x + width - pad - TextWidth(drawText$)
    Default
      textX = x + pad
  EndSelect
  If textX < x + pad And align <> 1
    textX = x + pad
  EndIf
  textY = y + ((height - TextHeight(drawText$)) / 2)
  If textY < y : textY = y : EndIf
  DrawText(textX, textY, drawText$, color)
EndProcedure

Procedure ProcessHandlingCanvasDrawCheck(columnX.i, rowY.i, columnWidth.i, rowHeight.i, checked.i, ghosted.i)
  Protected size.i = UiScaledCoord(13, gUiScale)
  Protected left.i
  Protected top.i
  Protected fill.i
  Protected border.i
  Protected mark.i
  Protected highlight.i
  If size < 10 : size = 10 : EndIf
  If size > rowHeight - 6 : size = rowHeight - 6 : EndIf
  If size < 8 : size = 8 : EndIf
  left = columnX + ((columnWidth - size) / 2)
  top = rowY + ((rowHeight - size) / 2)
  highlight = gThemeAccentColor
  border = highlight
  If gThemeDarkActive
    fill = RGB(62, 62, 62)
    mark = RGB(18, 18, 18)
  Else
    fill = RGB(255, 255, 255)
    mark = RGB(255, 255, 255)
  EndIf
  If checked
    fill = highlight
    border = highlight
  EndIf
  If ghosted
    fill = gThemeBackColor
    border = gThemeSubtleTextColor
    mark = gThemeSubtleTextColor
  EndIf
  Box(left, top, size, size, fill)
  LineXY(left, top, left + size - 1, top, border)
  LineXY(left, top, left, top + size - 1, border)
  LineXY(left + size - 1, top, left + size - 1, top + size - 1, border)
  LineXY(left, top + size - 1, left + size - 1, top + size - 1, border)
  If ghosted = #False And size >= 11
    LineXY(left + 1, top + 1, left + size - 2, top + 1, border)
    LineXY(left + 1, top + 1, left + 1, top + size - 2, border)
    LineXY(left + size - 2, top + 1, left + size - 2, top + size - 2, border)
    LineXY(left + 1, top + size - 2, left + size - 2, top + size - 2, border)
  EndIf
  If checked
    LineXY(left + (size * 3 / 10), top + (size * 5 / 10), left + (size * 45 / 100), top + (size * 7 / 10), mark)
    LineXY(left + (size * 45 / 100), top + (size * 7 / 10), left + (size * 75 / 100), top + (size * 3 / 10), mark)
    If size >= 12
      LineXY(left + (size * 3 / 10), top + (size * 5 / 10) + 1, left + (size * 45 / 100), top + (size * 7 / 10) + 1, mark)
      LineXY(left + (size * 45 / 100), top + (size * 7 / 10) + 1, left + (size * 75 / 100), top + (size * 3 / 10) + 1, mark)
    EndIf
  EndIf
EndProcedure

Procedure.s ProcessHandlingCanvasStateText(pid.i, state.i, status$)
  Protected text$ = Trim(status$)
  If text$ = ""
    text$ = ProcessHandlingThrottleSourceText(pid, state)
  EndIf
  If text$ = ""
    ProcedureReturn "Not slowed"
  EndIf
  If text$ = "User"
    ProcedureReturn "User slow"
  EndIf
  If text$ = "Auto"
    ProcedureReturn "Auto slow"
  EndIf
  If text$ = "External"
    ProcedureReturn "Other slow"
  EndIf
  ProcedureReturn text$
EndProcedure

Procedure.i ProcessHandlingCanvasColumnAt(x.i)
  Protected width.i
  Protected height.i
  Protected tableWidth.i
  Protected visibleRows.i
  Protected column.i
  Protected left.i
  Protected columnWidth.i
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn -1
  EndIf
  If StartDrawing(CanvasOutput(#GadgetProcessHandlingList)) = 0
    ProcedureReturn -1
  EndIf
  width = OutputWidth()
  height = OutputHeight()
  visibleRows = ProcessHandlingCanvasVisibleRowsFor(height)
  tableWidth = ProcessHandlingCanvasTableWidth(width, visibleRows)
  For column = 0 To #ProcessHandlingCanvasColumnCount - 1
    left = ProcessHandlingCanvasColumnLeftFor(tableWidth, column)
    columnWidth = ProcessHandlingCanvasColumnWidthFor(tableWidth, column)
    If x >= left And x < left + columnWidth
      StopDrawing()
      ProcedureReturn column
    EndIf
  Next
  StopDrawing()
  ProcedureReturn -1
EndProcedure

Procedure.i ProcessHandlingCanvasDisplayRowAt(y.i)
  Protected row.i
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn -1
  EndIf
  If y < ProcessHandlingCanvasHeaderHeight()
    ProcedureReturn -1
  EndIf
  row = gProcessHandlingScrollRow + ((y - ProcessHandlingCanvasHeaderHeight()) / ProcessHandlingCanvasRowHeight())
  If row < 0 Or row >= gProcessHandlingRowCount
    ProcedureReturn -1
  EndIf
  ProcedureReturn row
EndProcedure

Procedure ClampProcessHandlingScroll()
  Protected maxScroll.i
  maxScroll = gProcessHandlingRowCount - ProcessHandlingCanvasVisibleRows()
  If maxScroll < 0 : maxScroll = 0 : EndIf
  If gProcessHandlingScrollRow < 0 : gProcessHandlingScrollRow = 0 : EndIf
  If gProcessHandlingScrollRow > maxScroll : gProcessHandlingScrollRow = maxScroll : EndIf
EndProcedure

Procedure ProcessHandlingCanvasWheel(delta.i)
  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn
  EndIf
  If delta > 0
    gProcessHandlingScrollRow - 1
  ElseIf delta < 0
    gProcessHandlingScrollRow + 1
  EndIf
  ClampProcessHandlingScroll()
  DrawProcessHandlingCanvas()
EndProcedure

Procedure DrawProcessHandlingCanvas()
  Protected width.i
  Protected height.i
  Protected headerHeight.i
  Protected rowHeight.i
  Protected visibleRows.i
  Protected tableWidth.i
  Protected scrollWidth.i
  Protected scrollNeeded.i
  Protected row.i
  Protected displayRow.i
  Protected y.i
  Protected column.i
  Protected left.i
  Protected columnWidth.i
  Protected pid.i
  Protected name$
  Protected state.i
  Protected status$
  Protected cpuText$
  Protected found.i
  Protected userSlow.i
  Protected autoSlow.i
  Protected otherSlow.i
  Protected userGhost.i
  Protected kept.i
  Protected key$
  Protected color.i
  Protected headerBack.i
  Protected rowBack.i
  Protected dividerBack.i
  Protected lineColor.i
  Protected maxScroll.i
  Protected trackHeight.i
  Protected thumbHeight.i
  Protected thumbY.i
  Protected header$

  If IsGadget(#GadgetProcessHandlingList) = #False
    ProcedureReturn
  EndIf

  ClampProcessHandlingScroll()

  If StartDrawing(CanvasOutput(#GadgetProcessHandlingList)) = 0
    ProcedureReturn
  EndIf

  width = OutputWidth()
  height = OutputHeight()
  headerHeight = ProcessHandlingCanvasHeaderHeight()
  rowHeight = ProcessHandlingCanvasRowHeight()
  visibleRows = ProcessHandlingCanvasVisibleRowsFor(height)
  scrollWidth = ProcessHandlingCanvasScrollWidth()
  scrollNeeded = Bool(gProcessHandlingRowCount > visibleRows)
  tableWidth = ProcessHandlingCanvasTableWidth(width, visibleRows)
  rowBack = gThemeFieldBackColor
  headerBack = gThemeTabRestColor
  dividerBack = gThemeBackColor
  lineColor = gThemeBorderColor

  If gFontUi
    DrawingFont(FontID(gFontUi))
  EndIf
  DrawingMode(#PB_2DDrawing_Default)
  Box(0, 0, width, height, rowBack)
  Box(0, 0, tableWidth, headerHeight, headerBack)
  DrawingMode(#PB_2DDrawing_Transparent)

  For column = 0 To #ProcessHandlingCanvasColumnCount - 1
    left = ProcessHandlingCanvasColumnLeftFor(tableWidth, column)
    columnWidth = ProcessHandlingCanvasColumnWidthFor(tableWidth, column)
    Select column
      Case 0 : header$ = "Process"
      Case 1 : header$ = "CPU %"
      Case 2 : header$ = "User slow"
      Case 3 : header$ = "Auto"
      Case 4 : header$ = "Other"
      Case 5 : header$ = "Keep off"
      Case 6 : header$ = "State"
      Case 7 : header$ = "PID"
    EndSelect
    ProcessHandlingCanvasDrawText(header$, left, 0, columnWidth, headerHeight, gThemeTextColor, Bool(column > 0))
    If column > 0
      LineXY(left, 0, left, height - 1, lineColor)
    EndIf
  Next
  LineXY(0, 0, tableWidth - 1, 0, lineColor)
  LineXY(0, headerHeight - 1, tableWidth - 1, headerHeight - 1, lineColor)
  LineXY(0, 0, 0, height - 1, lineColor)
  LineXY(tableWidth - 1, 0, tableWidth - 1, height - 1, lineColor)
  LineXY(0, height - 1, tableWidth - 1, height - 1, lineColor)

  If gProcessHandlingScanning
    ProcessHandlingCanvasDrawText("Sampling for " + Str(#ProcessHandlingSampleMs / 1000) + " seconds...", 0, headerHeight, tableWidth, rowHeight, gThemeSubtleTextColor, 0)
  ElseIf gProcessHandlingRowCount = 0
    ProcessHandlingCanvasDrawText("No accessible processes in this sample.", 0, headerHeight, tableWidth, rowHeight, gThemeSubtleTextColor, 0)
  Else
    For row = 0 To visibleRows - 1
      displayRow = gProcessHandlingScrollRow + row
      If displayRow >= gProcessHandlingRowCount
        Break
      EndIf
      y = headerHeight + (row * rowHeight)
      pid = gProcessHandlingRowPid(displayRow)
      name$ = gProcessHandlingRowName(displayRow)
      If pid < 0
        Box(0, y, tableWidth, rowHeight, dividerBack)
        LineXY(UiScaledCoord(8, gUiScale), y + (rowHeight / 2), tableWidth - UiScaledCoord(8, gUiScale), y + (rowHeight / 2), lineColor)
        ProcessHandlingCanvasDrawText("Other processes", 0, y, tableWidth, rowHeight, gThemeSubtleTextColor, 1)
      Else
        state = -1
        status$ = ""
        cpuText$ = ""
        found = #False
        ForEach gProcessHandlingRows()
          If gProcessHandlingRows()\Pid = pid
            state = gProcessHandlingRows()\EcoState
            status$ = gProcessHandlingRows()\Status
            cpuText$ = StrD(gProcessHandlingRows()\CpuPercent, 2)
            found = #True
            Break
          EndIf
        Next
        If found = #False
          state = QueryProcessEcoThrottle(pid)
        EndIf
        If status$ = ""
          status$ = ProcessHandlingThrottleSourceText(pid, state)
        EndIf
        key$ = Str(pid)
        userSlow = Bool(FindMapElement(gProcessEcoThrottleUserPids(), key$))
        autoSlow = Bool(FindMapElement(gHighCpuAutoThrottlePids(), key$))
        otherSlow = Bool(state = 1 And userSlow = #False And autoSlow = #False)
        userGhost = Bool(ProcessHandlingSlowGhosted(pid, state) And userSlow = #False)
        kept = Bool(FindMapElement(gProcessEcoThrottleOptOutPids(), Str(pid)))
        color = gThemeTextColor
        If userGhost And state <> 0
          color = gThemeSubtleTextColor
        EndIf
        If row % 2 = 1
          If gThemeDarkActive
            Box(0, y, tableWidth, rowHeight, RGB(39, 39, 39))
          Else
            Box(0, y, tableWidth, rowHeight, RGB(250, 250, 250))
          EndIf
        EndIf
        ProcessHandlingCanvasDrawText(name$, ProcessHandlingCanvasColumnLeftFor(tableWidth, 0), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 0), rowHeight, color, 0)
        ProcessHandlingCanvasDrawText(cpuText$, ProcessHandlingCanvasColumnLeftFor(tableWidth, 1), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 1), rowHeight, gThemeTextColor, 2)
        If userGhost
          ProcessHandlingCanvasDrawText("-", ProcessHandlingCanvasColumnLeftFor(tableWidth, 2), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 2), rowHeight, gThemeSubtleTextColor, 1)
        Else
          ProcessHandlingCanvasDrawCheck(ProcessHandlingCanvasColumnLeftFor(tableWidth, 2), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 2), rowHeight, userSlow, #False)
        EndIf
        If autoSlow
          ProcessHandlingCanvasDrawText("Yes", ProcessHandlingCanvasColumnLeftFor(tableWidth, 3), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 3), rowHeight, gThemeSubtleTextColor, 1)
        EndIf
        If otherSlow
          ProcessHandlingCanvasDrawText("Yes", ProcessHandlingCanvasColumnLeftFor(tableWidth, 4), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 4), rowHeight, gThemeSubtleTextColor, 1)
        EndIf
        ProcessHandlingCanvasDrawCheck(ProcessHandlingCanvasColumnLeftFor(tableWidth, 5), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 5), rowHeight, kept, #False)
        ProcessHandlingCanvasDrawText(ProcessHandlingCanvasStateText(pid, state, status$), ProcessHandlingCanvasColumnLeftFor(tableWidth, 6), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 6), rowHeight, gThemeSubtleTextColor, 1)
        ProcessHandlingCanvasDrawText(Str(pid), ProcessHandlingCanvasColumnLeftFor(tableWidth, 7), y, ProcessHandlingCanvasColumnWidthFor(tableWidth, 7), rowHeight, gThemeSubtleTextColor, 1)
        LineXY(0, y + rowHeight - 1, tableWidth - 1, y + rowHeight - 1, lineColor)
      EndIf
    Next
  EndIf

  If scrollNeeded
    maxScroll = gProcessHandlingRowCount - visibleRows
    If maxScroll < 1 : maxScroll = 1 : EndIf
    trackHeight = height - headerHeight
    Box(width - scrollWidth, headerHeight, scrollWidth, trackHeight, gThemeBackColor)
    thumbHeight = (trackHeight * visibleRows) / gProcessHandlingRowCount
    If thumbHeight < rowHeight : thumbHeight = rowHeight : EndIf
    If thumbHeight > trackHeight : thumbHeight = trackHeight : EndIf
    thumbY = headerHeight + ((trackHeight - thumbHeight) * gProcessHandlingScrollRow / maxScroll)
    Box(width - scrollWidth + UiScaledCoord(3, gUiScale), thumbY, scrollWidth - UiScaledCoord(5, gUiScale), thumbHeight, gThemeSubtleTextColor)
    LineXY(width - scrollWidth, headerHeight, width - scrollWidth, height - 1, lineColor)
  EndIf

  StopDrawing()
EndProcedure
