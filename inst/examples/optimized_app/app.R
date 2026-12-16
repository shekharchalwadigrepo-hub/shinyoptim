library(shiny)
library(shinyoptim)

# Data loaded once (global scope) — good practice
data <- faithful

ui <- fluidPage(
  titlePanel("Optimized Sample App"),
  sidebarLayout(
    sidebarPanel(
      sliderInput("bins", "Number of bins:", min = 1, max = 50, value = 30),
      textInput("filter", "Filter:"),
      actionButton("go", "Compute")
    ),
    mainPanel(
      plotOutput("distPlot")
    )
  )
)

server <- function(input, output, session) {
  # Debounce chatty inputs
  bins <- debounced_input(reactive(input$bins), 300)

  # Cached reactive
  plot_data <- cached_reactive({
    req(bins())
    data[, 2]
  }, bins())

  # Cached plot
  output$distPlot <- renderPlot({
    req(plot_data())
    hist(plot_data(), breaks = bins(), col = "steelblue", border = "white",
         main = "Optimized histogram")
  }) |> bindCache(bins())
}

shinyApp(ui, server)
