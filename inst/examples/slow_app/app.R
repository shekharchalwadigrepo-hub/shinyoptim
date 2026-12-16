library(shiny)

ui <- fluidPage(
  titlePanel("Slow Sample App (for shinyoptim demo)"),
  sidebarLayout(
    sidebarPanel(
      sliderInput("bins", "Number of bins:", min = 1, max = 50, value = 30),
      textInput("filter", "Filter (chatty):"),
      actionButton("go", "Compute")
    ),
    mainPanel(
      plotOutput("distPlot"),
      tableOutput("table")
    )
  )
)

server <- function(input, output, session) {
  # Intentionally slow: data loading + sleep inside reactive
  data <- reactive({
    Sys.sleep(0.8)
    faithful
  })

  output$distPlot <- renderPlot({
    x <- data()[, 2]
    bins <- seq(min(x), max(x), length.out = input$bins + 1)
    hist(x, breaks = bins, col = "darkgray", border = "white")
  })

  output$table <- renderTable({
    head(data(), 20)
  })
}

shinyApp(ui, server)
