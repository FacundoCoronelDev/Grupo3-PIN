FROM mcr.microsoft.com/dotnet/sdk:10.0.404-noble@sha256:cf3f65c82e25016f002204a1940137934f5a368b4fa7084b6b744b08a4832eff AS build
WORKDIR /src

COPY src/Pin.Api/Pin.Api.csproj src/Pin.Api/
RUN dotnet restore src/Pin.Api/Pin.Api.csproj -p:Configuration=Release

COPY src/Pin.Api/ src/Pin.Api/
RUN dotnet publish src/Pin.Api/Pin.Api.csproj --configuration Release --no-restore --output /app/publish -p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0.15-noble@sha256:446dbac5f41166b69462c29c109999b5bfc893993c4fe112cfe4a25e953272c5 AS runtime
WORKDIR /app
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080

COPY --from=build /app/publish/ ./
USER $APP_UID
ENTRYPOINT ["dotnet", "Pin.Api.dll"]
