defmodule EchoServer do
  @moduledoc """
  Documentation for `EchoServer`.
  """
  def listen(port: port)
      when is_integer(port) and port >= 0 and port <= 65_535 do
    :gen_tcp.listen(
      port,
      [:binary, active: false, reuseaddr: true]
    )
  end

  def port(listener) do
    :inet.port(listener)
  end

  def accept(lsocket) do
    :gen_tcp.accept(lsocket)
  end

  def echo(socket) do
    case read(socket) do
      {:ok, data} ->
        case write(socket, data) do
          :ok -> echo(socket)
          {:error, reason} -> {:error, reason}
        end

      {:error, :closed} ->
        {:error, :closed}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def write(socket, data) do
    :gen_tcp.send(socket, data)
  end

  def read(socket) do
    :gen_tcp.recv(socket, 0)
  end

  @doc """
  This comment for 2 functions below
    0. waiting for connection. point of return from section 5
    1. accept new connection on the port
    2. create process that will handle this connection
    3. pass ownership off the connection to the process
    4. approve to start sever handling function(echo) for work
    5. return for waiting a new connection(section 0)
    6. if accept or ownership passing ends with error - return {:error, reason}.
  """

  def echo_handler(socket) do
    receive do
      :socket_ready ->
        try do
          echo(socket)
        after
          :gen_tcp.close(socket)
        end
    end
  end

  def serve(lsocket) do
    with {:ok, server_socket} <- accept(lsocket),
         pid <- spawn(fn -> echo_handler(server_socket) end),
         :ok <- :gen_tcp.controlling_process(server_socket, pid) do
      send(pid, :socket_ready)
      serve(lsocket)
    else
      {:error, reason} -> {:error, reason}
    end
  end
end
