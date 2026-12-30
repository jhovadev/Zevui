# DVUI coverage matrix (86/86)

Generated from `examples/ui-kit-gallery/gallery.zig` catalog, `framework/src/ui/kit/components/` and
`framework/src/ui/kit/dvui/`. *Tested* = rendered by `examples/ui-kit-gallery/contract_test.zig` on every
page × 7 themes × 2 densities against the DVUI API contract (zero duplicate IDs, zero vertical `gravity_y`,
zero non-Latin-1 glyphs, balanced nesting, zero leaks). The contract is not the real DVUI renderer.

| # | Component | Category | Pure model | DVUI adapter | In gallery | Tested | Registered |
|---|---|---|---|---|---|---|---|
| 1 | Button | actions | `components/actions/button.zig` | `actions.button` | yes | contract | yes |
| 2 | Button Group | actions | `components/actions/button_group.zig` | `actions.buttonGroup` | yes | contract | yes |
| 3 | Toggle | actions | `components/actions/toggle.zig` | `actions.toggle` | yes | contract | yes |
| 4 | Toggle Group | actions | `components/actions/toggle_group.zig` | `forms.toggleGroup` | yes | contract | yes |
| 5 | Kbd | actions | `components/actions/kbd.zig` | `actions.kbd` | yes | contract | yes |
| 6 | Input | forms | `components/forms/input.zig` | `inputs.input` | yes | contract | yes |
| 7 | Textarea | forms | `components/forms/textarea.zig` | `inputs.textarea` | yes | contract | yes |
| 8 | Input Group | forms | `components/forms/input_group.zig` | `inputs.inputGroup` | yes | contract | yes |
| 9 | Input OTP | forms | `components/forms/input_otp.zig` | `inputs.inputOtp` | yes | contract | yes |
| 10 | Label | forms | `components/forms/label.zig` | `inputs.label` | yes | contract | yes |
| 11 | Field | forms | `components/forms/field.zig` | `inputs.field` | yes | contract | yes |
| 12 | Checkbox | forms | `components/forms/checkbox.zig` | `inputs.checkbox` | yes | contract | yes |
| 13 | Switch | forms | `components/forms/switch.zig` | `inputs.switchControl` | yes | contract | yes |
| 14 | Radio Group | forms | `components/forms/radio_group.zig` | `inputs.radioGroup` | yes | contract | yes |
| 15 | Slider | forms | `components/forms/slider.zig` | `inputs.slider` | yes | contract | yes |
| 16 | Select | forms | `components/forms/select.zig` | `inputs.select` | yes | contract | yes |
| 17 | Native Select | forms | `components/forms/native_select.zig` | `inputs.nativeSelect` | yes | contract | yes |
| 18 | Combobox | forms | `components/forms/combobox.zig` | `inputs.combobox` | yes | contract | yes |
| 19 | Questionnaire | forms | `components/forms/questionnaire.zig` | `inputs.questionnaire` | yes | contract | yes |
| 20 | Date Picker | calendar | `components/forms/date_picker.zig` | `inputs.datePicker` | yes | contract | yes |
| 21 | Calendar | calendar | `components/data_display/calendar.zig` | `data.calendar` | yes | contract | yes |
| 22 | Data Table | data | `components/data_display/data_table.zig` | `data.dataTable` | yes | contract | yes |
| 23 | Table | data | `components/data_display/table.zig` | `data.table` | yes | contract | yes |
| 24 | Chart | data | `components/data_display/chart.zig` | `data.chart` | yes | contract | yes |
| 25 | Badge | data | `components/data_display/badge.zig` | `data.badge` | yes | contract | yes |
| 26 | Avatar | data | `components/data_display/avatar.zig` | `data.avatar` | yes | contract | yes |
| 27 | Item | data | `components/layout/item.zig` | `data.item` | yes | contract | yes |
| 28 | Typography | data | `components/data_display/typography.zig` | `data.typography` | yes | contract | yes |
| 29 | Attachment | data | `components/data_display/attachment.zig` | `data.attachment` | yes | contract | yes |
| 30 | Marker | data | `components/data_display/marker.zig` | `data.markerDot` | yes | contract | yes |
| 31 | Code Block | data | `components/data_display/code_block.zig` | `data.codeBlock` | yes | contract | yes |
| 32 | Bubble | data | `components/data_display/bubble.zig` | `data.bubble` | yes | contract | yes |
| 33 | Message | data | `components/data_display/message.zig` | `data.message` | yes | contract | yes |
| 34 | Message Scroller | data | `components/data_display/message_scroller.zig` | `data.messageScroller` | yes | contract | yes |
| 35 | Trace | data | `components/data_display/trace.zig` | `data.trace` | yes | contract | yes |
| 36 | Card | layout | `components/layout/card.zig` | `navigation.card` | yes | contract | yes |
| 37 | Separator | layout | `components/layout/separator.zig` | `navigation.separator` | yes | contract | yes |
| 38 | Aspect Ratio | layout | `components/layout/aspect_ratio.zig` | `navigation.aspectRatio` | yes | contract | yes |
| 39 | Collapsible | layout | `components/layout/collapsible.zig` | `navigation.collapsible` | yes | contract | yes |
| 40 | Accordion | layout | `components/layout/accordion.zig` | `navigation.accordionItem` | yes | contract | yes |
| 41 | Tabs | layout | `components/navigation/tabs.zig` | `navigation.tabs` | yes | contract | yes |
| 42 | Breadcrumb | layout | `components/navigation/breadcrumb.zig` | `navigation.breadcrumb` | yes | contract | yes |
| 43 | Pagination | layout | `components/navigation/pagination.zig` | `navigation.pagination` | yes | contract | yes |
| 44 | Menubar | layout | `components/navigation/menubar.zig` | `navigation.menubar` | yes | contract | yes |
| 45 | Navigation Menu | layout | `components/navigation/navigation_menu.zig` | `navigation.navigationMenu` | yes | contract | yes |
| 46 | Sidebar | layout | `components/navigation/sidebar.zig` | `navigation.sidebar` | yes | contract | yes |
| 47 | Scroll Area | layout | `components/layout/scroll_area.zig` | `navigation.scrollArea` | yes | contract | yes |
| 48 | Resizable | layout | `components/layout/resizable.zig` | `navigation.resizable` | yes | contract | yes |
| 49 | Carousel | layout | `components/layout/carousel.zig` | `navigation.carousel` | yes | contract | yes |
| 50 | Direction | layout | `components/utilities/direction.zig` | `navigation.directionRow` | yes | contract | yes |
| 51 | Dialog | overlays | `components/overlays/dialog.zig` | `overlay.dialog` | yes | contract | yes |
| 52 | Alert Dialog | overlays | `components/overlays/alert_dialog.zig` | `overlay.alertDialog` | yes | contract | yes |
| 53 | Sheet | overlays | `components/overlays/sheet.zig` | `overlay.sheet` | yes | contract | yes |
| 54 | Drawer | overlays | `components/overlays/drawer.zig` | `overlay.drawer` | yes | contract | yes |
| 55 | Popover | overlays | `components/overlays/popover.zig` | `overlay.popover` | yes | contract | yes |
| 56 | Tooltip | overlays | `components/overlays/tooltip.zig` | `overlay.tooltip` | yes | contract | yes |
| 57 | Hover Card | overlays | `components/overlays/hover_card.zig` | `overlay.hoverCard` | yes | contract | yes |
| 58 | Dropdown Menu | overlays | `components/overlays/dropdown_menu.zig` | `overlay.dropdownMenu` | yes | contract | yes |
| 59 | Context Menu | overlays | `components/overlays/context_menu.zig` | `overlay.contextMenu` | yes | contract | yes |
| 60 | Command | overlays | `components/navigation/command.zig` | `overlay.command` | yes | contract | yes |
| 61 | Alert | feedback | `components/feedback/alert.zig` | `feedback.alert` | yes | contract | yes |
| 62 | Toast | feedback | `components/feedback/toast.zig` | `feedback.toaster` | yes | contract | yes |
| 63 | Progress | feedback | `components/feedback/progress.zig` | `feedback.progress` | yes | contract | yes |
| 64 | Skeleton | feedback | `components/feedback/skeleton.zig` | `feedback.skeleton` | yes | contract | yes |
| 65 | Spinner | feedback | `components/feedback/spinner.zig` | `feedback.spinner` | yes (`spinnerArc`) | contract | yes |
| 66 | Empty | feedback | `components/data_display/empty.zig` | `feedback.empty` | yes | contract | yes |
| 67 | Chat | ai | `components/ai/chat.zig` | `ai.chat` | yes | contract | yes |
| 68 | Prompt Input | ai | `components/ai/prompt_input.zig` | `ai.promptInput` | yes (via Chat) | contract | yes |
| 69 | Suggestion | ai | `components/ai/suggestion.zig` | `ai.suggestion` | yes (via Chat, empty thread) | contract | yes |
| 70 | Model Selector | ai | `components/ai/model_selector.zig` | `ai.modelSelector` | yes | contract | yes |
| 71 | Context | ai | `components/ai/context.zig` | `ai.context` | yes | contract | yes |
| 72 | Inline Citation | ai | `components/ai/inline_citation.zig` | `ai.inlineCitation` | yes | contract | yes |
| 73 | Sources | ai | `components/ai/sources.zig` | `ai.sources` | yes | contract | yes |
| 74 | Chain of Thought | ai | `components/ai/chain_of_thought.zig` | `ai.chainOfThought` | yes | contract | yes |
| 75 | Reasoning | ai | `components/ai/reasoning.zig` | `ai.reasoning` | yes | contract | yes |
| 76 | Plan | ai | `components/ai/plan.zig` | `ai.plan` | yes | contract | yes |
| 77 | Task | ai | `components/ai/task.zig` | `ai.task` | yes | contract | yes |
| 78 | Tool | ai | `components/ai/tool.zig` | `ai.tool` | yes | contract | yes |
| 79 | Subagent | ai | `components/ai/subagent.zig` | `ai.subagent` | yes | contract | yes |
| 80 | Confirmation | ai | `components/ai/confirmation.zig` | `ai.confirmation` | yes | contract | yes |
| 81 | Checkpoint | ai | `components/ai/checkpoint.zig` | `ai.checkpoints` | yes | contract | yes |
| 82 | Queue | ai | `components/ai/queue.zig` | `ai.queue` | yes | contract | yes |
| 83 | Terminal | ai | `components/ai/terminal.zig` | `ai.terminal` | yes | contract | yes |
| 84 | Test Results | ai | `components/ai/test_results.zig` | `ai.testResults` | yes | contract | yes |
| 85 | Stack Trace | ai | `components/ai/stack_trace.zig` | `ai.stackTrace` | yes | contract | yes |
| 86 | File Tree | ai | `components/ai/file_tree.zig` | `data.fileTree` | yes | contract | yes |
